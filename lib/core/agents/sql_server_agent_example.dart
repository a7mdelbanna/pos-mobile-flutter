import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

import '../services/message_bus.dart';
import '../services/service_locator.dart';
import 'sql_server_network_manager_agent.dart';
import '../../data/models/database_config.dart';

/// Example usage of the SQL Server Network Manager Agent
/// 
/// This file demonstrates how to:
/// 1. Configure and initialize the SQL Server Network Manager Agent
/// 2. Integrate with the message bus system
/// 3. Handle database operations through the agent
/// 4. Monitor connection health and status
/// 5. Handle offline scenarios and error recovery
class SqlServerAgentExample {
  late SqlServerNetworkManagerAgent _sqlServerAgent;
  late MessageBus _messageBus;
  late Logger _logger;

  /// Initialize the SQL Server Agent with production configuration
  Future<void> initializeProductionAgent() async {
    _logger = Logger(
      level: kDebugMode ? Level.debug : Level.info,
      printer: PrettyPrinter(
        methodCount: 2,
        errorMethodCount: 8,
        lineLength: 120,
        colors: true,
        printEmojis: true,
        printTime: true,
      ),
    );

    // Create message bus
    _messageBus = MessageBus(
      config: const MessageBusConfig(
        maxRetries: 3,
        retryDelay: Duration(seconds: 2),
        maxQueueSize: 1000,
        messageTimeout: Duration(minutes: 5),
        enableDeadLetterQueue: true,
        processingTimeout: Duration(seconds: 30),
        enableMetrics: true,
      ),
      logger: _logger,
    );

    // Production database configuration
    final dbConfig = DatabaseConfig.production(
      server: 'your-sql-server.company.com',
      database: 'POS_Database',
      username: 'pos_app_user',
      password: 'secure_password_here',
      apiServerBaseUrl: 'https://your-api-server.com/api',
      instanceName: 'SQLEXPRESS', // Optional: specify SQL Server instance
    );

    // Create and initialize the SQL Server Agent
    _sqlServerAgent = SqlServerNetworkManagerAgent(
      config: dbConfig,
      messageBus: _messageBus,
      logger: _logger,
    );

    // Initialize the agent
    final initialized = await _sqlServerAgent.initialize();
    if (!initialized) {
      throw Exception('Failed to initialize SQL Server Agent');
    }

    // Start the agent
    await _sqlServerAgent.start();

    // Register with service locator for dependency injection
    ServiceLocator.instance.registerSingleton<SqlServerNetworkManagerAgent>(_sqlServerAgent);

    _logger.i('SQL Server Network Manager Agent initialized and started successfully');
  }

  /// Initialize the SQL Server Agent with development configuration
  Future<void> initializeDevelopmentAgent() async {
    _logger = Logger(level: Level.debug);
    _messageBus = MessageBus(logger: _logger);

    // Development database configuration
    final dbConfig = DatabaseConfig.development(
      server: 'localhost',
      database: 'POS_Development',
      username: 'dev_user',
      password: 'dev_password',
      apiServerBaseUrl: 'http://localhost:5000/api',
    );

    _sqlServerAgent = SqlServerNetworkManagerAgent(
      config: dbConfig,
      messageBus: _messageBus,
      logger: _logger,
    );

    await _sqlServerAgent.initialize();
    await _sqlServerAgent.start();

    _logger.i('Development SQL Server Agent initialized');
  }

  /// Example: Execute a SELECT query through the message bus
  Future<List<Map<String, dynamic>>> getProducts({
    String? category,
    bool? active,
    int limit = 50,
  }) async {
    try {
      final response = await _messageBus.request(
        topic: 'database.query',
        data: {
          'sql': '''
            SELECT 
              ProductID, 
              ProductName, 
              Category, 
              Price, 
              Stock, 
              IsActive,
              CreatedDate,
              ModifiedDate
            FROM Products 
            WHERE (@Category IS NULL OR Category = @Category)
              AND (@Active IS NULL OR IsActive = @Active)
            ORDER BY ProductName
            OFFSET 0 ROWS FETCH NEXT @Limit ROWS ONLY
          ''',
          'parameters': [
            {'name': '@Category', 'value': category, 'sqlType': 'NVARCHAR', 'size': 50},
            {'name': '@Active', 'value': active, 'sqlType': 'BIT'},
            {'name': '@Limit', 'value': limit, 'sqlType': 'INT'},
          ],
          'useCache': true,
          'cacheDuration': 300000, // 5 minutes
        },
        timeout: const Duration(seconds: 30),
      );

      if (response?.data != null && response!.data['success'] == true) {
        return List<Map<String, dynamic>>.from(response.data['data'] ?? []);
      } else {
        _logger.e('Query failed: ${response?.data['error']}');
        return [];
      }
    } catch (e, stackTrace) {
      _logger.e('Error executing product query', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  /// Example: Execute an INSERT operation with transaction
  Future<bool> createProduct({
    required String productName,
    required String category,
    required double price,
    required int stock,
    bool isActive = true,
  }) async {
    try {
      // Begin transaction
      final transactionResponse = await _messageBus.request(
        topic: 'database.transaction.begin',
        data: {
          'isolationLevel': 'READ_COMMITTED',
          'transactionName': 'CreateProduct',
        },
        timeout: const Duration(seconds: 10),
      );

      if (transactionResponse?.data['success'] != true) {
        throw Exception('Failed to begin transaction');
      }

      final transactionId = transactionResponse!.data['transactionId'];

      try {
        // Insert product
        final insertResponse = await _messageBus.request(
          topic: 'database.execute',
          data: {
            'sql': '''
              INSERT INTO Products (ProductName, Category, Price, Stock, IsActive, CreatedDate, ModifiedDate)
              VALUES (@ProductName, @Category, @Price, @Stock, @IsActive, GETDATE(), GETDATE());
              SELECT SCOPE_IDENTITY() as NewProductID;
            ''',
            'parameters': [
              {'name': '@ProductName', 'value': productName, 'sqlType': 'NVARCHAR', 'size': 100},
              {'name': '@Category', 'value': category, 'sqlType': 'NVARCHAR', 'size': 50},
              {'name': '@Price', 'value': price, 'sqlType': 'DECIMAL'},
              {'name': '@Stock', 'value': stock, 'sqlType': 'INT'},
              {'name': '@IsActive', 'value': isActive, 'sqlType': 'BIT'},
            ],
            'transactionId': transactionId,
          },
          timeout: const Duration(seconds: 15),
        );

        if (insertResponse?.data['success'] == true && insertResponse!.data['rowsAffected'] > 0) {
          // Commit transaction
          await _messageBus.request(
            topic: 'database.transaction.commit',
            data: {'transactionId': transactionId},
          );

          _logger.i('Product created successfully: $productName');
          return true;
        } else {
          throw Exception('Insert failed: ${insertResponse?.data['error']}');
        }
      } catch (e) {
        // Rollback transaction on error
        await _messageBus.request(
          topic: 'database.transaction.rollback',
          data: {'transactionId': transactionId},
        );
        rethrow;
      }
    } catch (e, stackTrace) {
      _logger.e('Error creating product', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Example: Execute a batch of operations
  Future<bool> processBulkPriceUpdate(List<Map<String, dynamic>> priceUpdates) async {
    try {
      final queries = priceUpdates.map((update) =>
        'UPDATE Products SET Price = @Price, ModifiedDate = GETDATE() WHERE ProductID = @ProductID'
      ).toList();

      final parameterSets = priceUpdates.map((update) => [
        {'name': '@Price', 'value': update['price'], 'sqlType': 'DECIMAL'},
        {'name': '@ProductID', 'value': update['productId'], 'sqlType': 'INT'},
      ]).toList();

      final response = await _messageBus.request(
        topic: 'database.batch',
        data: {
          'queries': queries,
          'parameterSets': parameterSets,
          'stopOnFirstError': true,
        },
        timeout: const Duration(minutes: 2),
      );

      if (response?.data['success'] == true) {
        final results = response!.data['results'] as List;
        final successCount = results.where((r) => r['success'] == true).length;
        _logger.i('Bulk price update completed: $successCount/${results.length} successful');
        return successCount == results.length;
      } else {
        _logger.e('Batch operation failed: ${response?.data['error']}');
        return false;
      }
    } catch (e, stackTrace) {
      _logger.e('Error processing bulk price update', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Example: Execute a stored procedure
  Future<Map<String, dynamic>?> generateSalesReport({
    required DateTime startDate,
    required DateTime endDate,
    String? category,
  }) async {
    try {
      final response = await _messageBus.request(
        topic: 'database.stored_procedure',
        data: {
          'procedureName': 'sp_GenerateSalesReport',
          'parameters': [
            {'name': '@StartDate', 'value': startDate.toIso8601String(), 'sqlType': 'DATETIME2'},
            {'name': '@EndDate', 'value': endDate.toIso8601String(), 'sqlType': 'DATETIME2'},
            {'name': '@Category', 'value': category, 'sqlType': 'NVARCHAR', 'size': 50},
            {'name': '@TotalSales', 'value': null, 'sqlType': 'DECIMAL', 'isOutput': true},
            {'name': '@TotalOrders', 'value': null, 'sqlType': 'INT', 'isOutput': true},
          ],
        },
        timeout: const Duration(minutes: 5),
      );

      if (response?.data['success'] == true) {
        return {
          'reportData': response!.data['resultSets'],
          'totalSales': response.data['outputParameters']?['@TotalSales'],
          'totalOrders': response.data['outputParameters']?['@TotalOrders'],
          'returnValue': response.data['returnValue'],
        };
      } else {
        _logger.e('Stored procedure failed: ${response?.data['error']}');
        return null;
      }
    } catch (e, stackTrace) {
      _logger.e('Error executing sales report', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  /// Example: Monitor connection health
  void startHealthMonitoring() {
    // Subscribe to connection status changes
    _messageBus.subscribe(
      topic: 'database.connection.status_changed',
      handler: _ConnectionStatusHandler(_logger),
    );

    // Subscribe to connection failures
    _messageBus.subscribe(
      topic: 'database.connection.failed',
      handler: _ConnectionFailureHandler(_logger),
    );

    // Periodic health check
    Timer.periodic(const Duration(minutes: 1), (timer) async {
      try {
        final response = await _messageBus.request(
          topic: 'database.connection.status',
          data: {},
          timeout: const Duration(seconds: 10),
        );

        if (response?.data != null) {
          final isConnected = response!.data['isConnected'] as bool? ?? false;
          final statistics = response.data['statistics'] as Map<String, dynamic>? ?? {};
          
          _logger.d('Database health check - Connected: $isConnected, Stats: $statistics');
          
          // Handle degraded performance
          final avgResponseTime = statistics['averageResponseTime'] as double? ?? 0.0;
          if (avgResponseTime > 2000) { // > 2 seconds
            _logger.w('Database performance is degraded (avg response: ${avgResponseTime}ms)');
          }
        }
      } catch (e) {
        _logger.e('Health check failed: $e');
      }
    });
  }

  /// Example: Handle offline scenarios
  Future<List<Map<String, dynamic>>> getProductsWithOfflineSupport({
    String? category,
    bool? active,
    int limit = 50,
  }) async {
    try {
      // First try to get fresh data
      final products = await getProducts(category: category, active: active, limit: limit);
      
      if (products.isNotEmpty) {
        return products;
      }

      // If online query failed or returned no data, try cached data
      _logger.i('Attempting to retrieve cached product data');
      
      // This would typically involve querying local SQLite database
      // For demonstration, we'll simulate cached data
      return _getCachedProducts(category: category, active: active, limit: limit);
      
    } catch (e, stackTrace) {
      _logger.e('Error getting products with offline support', error: e, stackTrace: stackTrace);
      
      // Fallback to cached data
      return _getCachedProducts(category: category, active: active, limit: limit);
    }
  }

  List<Map<String, dynamic>> _getCachedProducts({
    String? category,
    bool? active,
    int limit = 50,
  }) {
    // This would normally query the local SQLite cache
    // For demonstration purposes, return sample data
    _logger.w('Using cached product data due to connectivity issues');
    
    return [
      {
        'ProductID': 1,
        'ProductName': 'Sample Product 1',
        'Category': category ?? 'Electronics',
        'Price': 29.99,
        'Stock': 10,
        'IsActive': active ?? true,
        'CreatedDate': DateTime.now().subtract(const Duration(days: 30)).toIso8601String(),
        'ModifiedDate': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
        '_cached': true,
      },
      // Add more sample data as needed
    ];
  }

  /// Clean up resources
  Future<void> dispose() async {
    await _sqlServerAgent.dispose();
    await _messageBus.dispose();
  }
}

/// Handler for connection status changes
class _ConnectionStatusHandler implements IMessageHandler {
  _ConnectionStatusHandler(this._logger);

  final Logger _logger;

  @override
  List<String> get subscribedTopics => ['database.connection.status_changed'];

  @override
  bool canHandle(String topic) => subscribedTopics.contains(topic);

  @override
  int getPriorityFor(String topic) => 2;

  @override
  Future<String?> handleMessage(Message message) async {
    try {
      final status = message.data['status'] as Map<String, dynamic>?;
      if (status != null) {
        final connectionState = status['state'] as String?;
        final isUsable = status['isUsable'] as bool? ?? false;
        
        _logger.i('Database connection status changed: $connectionState (usable: $isUsable)');
        
        if (!isUsable) {
          _logger.w('Database connection is not usable, operations may be queued or cached');
        }
      }
      
      return null; // Success
    } catch (e, stackTrace) {
      _logger.e('Error handling connection status change', error: e, stackTrace: stackTrace);
      return e.toString(); // Error
    }
  }
}

/// Handler for connection failures
class _ConnectionFailureHandler implements IMessageHandler {
  _ConnectionFailureHandler(this._logger);

  final Logger _logger;

  @override
  List<String> get subscribedTopics => ['database.connection.failed'];

  @override
  bool canHandle(String topic) => subscribedTopics.contains(topic);

  @override
  int getPriorityFor(String topic) => 4; // High priority

  @override
  Future<String?> handleMessage(Message message) async {
    try {
      final error = message.data['error'] as String?;
      final attempts = message.data['attempts'] as int? ?? 0;
      final circuitOpen = message.data['circuitOpen'] as bool? ?? false;
      
      _logger.e('Database connection failed after $attempts attempts: $error');
      
      if (circuitOpen) {
        _logger.e('Database connection circuit breaker is open - entering degraded mode');
        // Notify UI components to show offline mode
        // Implement additional fallback logic here
      }
      
      return null; // Success
    } catch (e, stackTrace) {
      _logger.e('Error handling connection failure', error: e, stackTrace: stackTrace);
      return e.toString(); // Error
    }
  }
}