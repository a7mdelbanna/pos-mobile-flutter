import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:logger/logger.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:uuid/uuid.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../../data/models/database_config.dart';
import '../../data/models/query_result.dart';
import '../../data/models/connection_status.dart';

/// SQL parameter for prepared statements
class SqlParameter {
  const SqlParameter({
    required this.name,
    required this.value,
    this.sqlType = 'NVARCHAR',
    this.size,
    this.isOutput = false,
  });

  final String name;
  final dynamic value;
  final String sqlType;
  final int? size;
  final bool isOutput;

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'value': value,
      'sqlType': sqlType,
      'size': size,
      'isOutput': isOutput,
    };
  }
}

/// Transaction context for managing database transactions
class TransactionContext {
  TransactionContext({
    required this.id,
    required this.isolationLevel,
    this.name,
    this.timeout,
  }) : startTime = DateTime.now();

  final String id;
  final String isolationLevel;
  final String? name;
  final Duration? timeout;
  final DateTime startTime;
  
  bool _isCommitted = false;
  bool _isRolledBack = false;
  final List<String> _savepoints = [];

  bool get isActive => !_isCommitted && !_isRolledBack;
  bool get isCommitted => _isCommitted;
  bool get isRolledBack => _isRolledBack;
  List<String> get savepoints => List.unmodifiable(_savepoints);
  Duration get duration => DateTime.now().difference(startTime);

  void addSavepoint(String name) {
    if (isActive) _savepoints.add(name);
  }

  void removeSavepoint(String name) {
    _savepoints.remove(name);
  }

  void markCommitted() {
    _isCommitted = true;
  }

  void markRolledBack() {
    _isRolledBack = true;
  }
}

/// Offline operation for queueing when disconnected
class OfflineOperation {
  OfflineOperation({
    required this.id,
    required this.type,
    required this.query,
    this.parameters = const [],
    this.priority = 1,
    this.retryCount = 0,
    this.maxRetries = 3,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String type; // 'execute', 'batch', 'storedProcedure'
  final String query;
  final List<SqlParameter> parameters;
  final int priority;
  final int retryCount;
  final int maxRetries;
  final DateTime createdAt;

  bool get canRetry => retryCount < maxRetries;

  OfflineOperation copyWith({
    int? retryCount,
    int? priority,
  }) {
    return OfflineOperation(
      id: id,
      type: type,
      query: query,
      parameters: parameters,
      priority: priority ?? this.priority,
      retryCount: retryCount ?? this.retryCount,
      maxRetries: maxRetries,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'query': query,
      'parameters': parameters.map((p) => p.toMap()).toList(),
      'priority': priority,
      'retryCount': retryCount,
      'maxRetries': maxRetries,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory OfflineOperation.fromMap(Map<String, dynamic> map) {
    return OfflineOperation(
      id: map['id'],
      type: map['type'],
      query: map['query'],
      parameters: (map['parameters'] as List<dynamic>?)
          ?.map((p) => SqlParameter(
                name: p['name'],
                value: p['value'],
                sqlType: p['sqlType'] ?? 'NVARCHAR',
                size: p['size'],
                isOutput: p['isOutput'] ?? false,
              ))
          .toList() ?? [],
      priority: map['priority'] ?? 1,
      retryCount: map['retryCount'] ?? 0,
      maxRetries: map['maxRetries'] ?? 3,
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}

/// Connection pool entry
class PooledConnection {
  PooledConnection({
    required this.id,
    required this.createdAt,
    required this.lastUsed,
    this.isActive = false,
    this.currentTransaction,
  });

  final String id;
  final DateTime createdAt;
  DateTime lastUsed;
  bool isActive;
  TransactionContext? currentTransaction;
  
  Duration get age => DateTime.now().difference(createdAt);
  Duration get idleTime => DateTime.now().difference(lastUsed);

  void markUsed() {
    lastUsed = DateTime.now();
    isActive = true;
  }

  void markReleased() {
    isActive = false;
    currentTransaction = null;
  }

  bool shouldRetire(Duration maxLifetime) {
    return age > maxLifetime;
  }
}

/// Comprehensive database service with connection pooling and offline support
class DatabaseService {
  DatabaseService({
    required DatabaseConfig config,
    Logger? logger,
    Dio? httpClient,
  }) : _config = config,
       _logger = logger ?? Logger(),
       _httpClient = httpClient ?? Dio() {
    _initialize();
  }

  final DatabaseConfig _config;
  final Logger _logger;
  final Dio _httpClient;
  final Uuid _uuid = const Uuid();

  // Connection Pool Management
  final Queue<PooledConnection> _availableConnections = Queue<PooledConnection>();
  final Map<String, PooledConnection> _activeConnections = {};
  final Map<String, Completer<PooledConnection>> _connectionWaiters = {};
  int _totalConnections = 0;
  
  // Status and Health Monitoring
  ConnectionStatus? _currentStatus;
  Timer? _healthCheckTimer;
  Timer? _connectionCleanupTimer;
  final StreamController<ConnectionStatus> _statusController = 
      StreamController<ConnectionStatus>.broadcast();

  // Transaction Management
  final Map<String, TransactionContext> _activeTransactions = {};

  // Offline Operations
  Database? _localDatabase;
  final Queue<OfflineOperation> _offlineQueue = Queue<OfflineOperation>();
  StreamSubscription<ConnectivityResult>? _connectivitySubscription;
  bool _isOnline = true;

  // Query Cache
  final Map<String, dynamic> _queryCache = {};
  static const int _maxCacheSize = 1000;

  // Statistics
  int _totalQueries = 0;
  int _successfulQueries = 0;
  int _failedQueries = 0;
  Duration _totalResponseTime = Duration.zero;

  // Getters
  Stream<ConnectionStatus> get statusStream => _statusController.stream;
  ConnectionStatus? get currentStatus => _currentStatus;
  bool get isConnected => _currentStatus?.isUsable ?? false;
  bool get isOnline => _isOnline;
  int get activeConnections => _activeConnections.length;
  int get availableConnections => _availableConnections.length;
  int get totalConnections => _totalConnections;
  int get queuedOperations => _offlineQueue.length;

  /// Initialize the database service
  void _initialize() {
    _logger.i('Initializing DatabaseService with config: ${_config.server}:${_config.port}');
    
    // Set up HTTP client
    _setupHttpClient();
    
    // Initialize local database for caching
    _initializeLocalDatabase();
    
    // Monitor network connectivity
    _setupConnectivityMonitoring();
    
    // Start periodic health checks
    _startHealthMonitoring();
    
    // Start connection pool cleanup
    _startConnectionCleanup();
    
    // Initial connection
    _createInitialConnections();
  }

  void _setupHttpClient() {
    final apiConfig = _config.apiConfig;
    
    _httpClient.options.baseUrl = apiConfig['baseUrl'] ?? '';
    _httpClient.options.connectTimeout = Duration(milliseconds: apiConfig['timeout'] ?? 30000);
    _httpClient.options.receiveTimeout = Duration(milliseconds: apiConfig['timeout'] ?? 30000);
    _httpClient.options.sendTimeout = Duration(milliseconds: apiConfig['timeout'] ?? 30000);
    _httpClient.options.headers.addAll(apiConfig['headers'] ?? {});

    // Add request/response interceptors for logging and error handling
    _httpClient.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          _logger.d('HTTP Request: ${options.method} ${options.uri}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          _logger.d('HTTP Response: ${response.statusCode} ${response.requestOptions.uri}');
          handler.next(response);
        },
        onError: (error, handler) {
          _logger.e('HTTP Error: ${error.message}', error: error);
          handler.next(error);
        },
      ),
    );
  }

  Future<void> _initializeLocalDatabase() async {
    try {
      final databasesPath = await getDatabasesPath();
      final path = join(databasesPath, 'pos_cache.db');
      
      _localDatabase = await openDatabase(
        path,
        version: 1,
        onCreate: (db, version) async {
          // Create tables for caching and offline operations
          await db.execute('''
            CREATE TABLE query_cache (
              key TEXT PRIMARY KEY,
              value TEXT,
              created_at INTEGER,
              expires_at INTEGER
            )
          ''');
          
          await db.execute('''
            CREATE TABLE offline_operations (
              id TEXT PRIMARY KEY,
              type TEXT,
              query_text TEXT,
              parameters TEXT,
              priority INTEGER,
              retry_count INTEGER,
              max_retries INTEGER,
              created_at INTEGER
            )
          ''');
          
          await db.execute('''
            CREATE TABLE connection_history (
              id TEXT PRIMARY KEY,
              status TEXT,
              timestamp INTEGER,
              response_time INTEGER,
              error_message TEXT
            )
          ''');
        },
      );
      
      // Load offline operations from database
      await _loadOfflineOperations();
      
      _logger.i('Local database initialized successfully');
    } catch (e, stackTrace) {
      _logger.e('Failed to initialize local database', error: e, stackTrace: stackTrace);
    }
  }

  void _setupConnectivityMonitoring() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      (ConnectivityResult result) {
        final wasOnline = _isOnline;
        _isOnline = result != ConnectivityResult.none;
        
        if (!wasOnline && _isOnline) {
          _logger.i('Network connection restored, processing offline queue');
          _processOfflineQueue();
          _updateConnectionStatus();
        } else if (wasOnline && !_isOnline) {
          _logger.w('Network connection lost, switching to offline mode');
          _updateConnectionStatus();
        }
      },
    );
  }

  void _startHealthMonitoring() {
    _healthCheckTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _performHealthCheck(),
    );
  }

  void _startConnectionCleanup() {
    _connectionCleanupTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => _cleanupConnections(),
    );
  }

  Future<void> _createInitialConnections() async {
    for (int i = 0; i < _config.minPoolSize; i++) {
      try {
        await _createConnection();
      } catch (e) {
        _logger.w('Failed to create initial connection $i: $e');
      }
    }
    _updateConnectionStatus();
  }

  Future<PooledConnection> _createConnection() async {
    final connectionId = _uuid.v4();
    
    try {
      // Test connection via API
      final response = await _httpClient.post(
        '/connection/test',
        data: _config.apiConfig['connectionConfig'],
        options: Options(
          sendTimeout: _config.connectionTimeout,
          receiveTimeout: _config.connectionTimeout,
        ),
      );

      if (response.statusCode == 200) {
        final connection = PooledConnection(
          id: connectionId,
          createdAt: DateTime.now(),
          lastUsed: DateTime.now(),
        );
        
        _availableConnections.add(connection);
        _totalConnections++;
        
        _logger.d('Created connection $connectionId');
        return connection;
      } else {
        throw Exception('Connection test failed with status: ${response.statusCode}');
      }
    } catch (e) {
      _logger.e('Failed to create connection $connectionId: $e');
      rethrow;
    }
  }

  Future<PooledConnection> _acquireConnection() async {
    // Check if we have available connections
    if (_availableConnections.isNotEmpty) {
      final connection = _availableConnections.removeFirst();
      connection.markUsed();
      _activeConnections[connection.id] = connection;
      return connection;
    }

    // Try to create new connection if under max pool size
    if (_totalConnections < _config.maxPoolSize) {
      try {
        final connection = await _createConnection();
        connection.markUsed();
        _activeConnections[connection.id] = connection;
        return connection;
      } catch (e) {
        _logger.w('Failed to create new connection: $e');
      }
    }

    // Wait for available connection
    final completer = Completer<PooledConnection>();
    final waiterId = _uuid.v4();
    _connectionWaiters[waiterId] = completer;
    
    // Timeout after connection timeout period
    Timer(_config.connectionTimeout, () {
      if (!completer.isCompleted) {
        _connectionWaiters.remove(waiterId);
        completer.completeError(TimeoutException(
          'Timeout waiting for database connection',
          _config.connectionTimeout,
        ));
      }
    });

    return completer.future;
  }

  void _releaseConnection(PooledConnection connection) {
    connection.markReleased();
    _activeConnections.remove(connection.id);
    
    // Check if connection should be retired
    if (connection.shouldRetire(_config.connectionLifetime)) {
      _totalConnections--;
      _logger.d('Retired connection ${connection.id} due to age');
    } else {
      _availableConnections.add(connection);
    }

    // Wake up waiters
    if (_connectionWaiters.isNotEmpty) {
      final waiter = _connectionWaiters.values.first;
      final waiterId = _connectionWaiters.keys.first;
      _connectionWaiters.remove(waiterId);
      
      if (_availableConnections.isNotEmpty) {
        final newConnection = _availableConnections.removeFirst();
        newConnection.markUsed();
        _activeConnections[newConnection.id] = newConnection;
        waiter.complete(newConnection);
      }
    }
  }

  void _cleanupConnections() {
    final now = DateTime.now();
    final connectionsToRemove = <PooledConnection>[];

    // Clean up idle connections
    for (final connection in _availableConnections) {
      if (connection.shouldRetire(_config.connectionLifetime) || 
          connection.idleTime > const Duration(minutes: 30)) {
        connectionsToRemove.add(connection);
      }
    }

    for (final connection in connectionsToRemove) {
      _availableConnections.remove(connection);
      _totalConnections--;
      _logger.d('Cleaned up idle connection ${connection.id}');
    }

    // Ensure minimum pool size
    final connectionsNeeded = _config.minPoolSize - _totalConnections;
    for (int i = 0; i < connectionsNeeded; i++) {
      _createConnection().catchError((e) {
        _logger.w('Failed to create replacement connection: $e');
      });
    }
  }

  Future<void> _performHealthCheck() async {
    final startTime = DateTime.now();
    
    try {
      if (!_isOnline) {
        _updateConnectionStatus(ConnectionStatus.failed(
          connectionId: _uuid.v4(),
          errorMessage: 'Network offline',
          server: _config.server,
          database: _config.database,
          username: _config.username,
        ));
        return;
      }

      final response = await _httpClient.post(
        '/connection/health',
        data: {'connectionConfig': _config.apiConfig['connectionConfig']},
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );

      final responseTime = DateTime.now().difference(startTime);
      
      if (response.statusCode == 200) {
        final data = response.data;
        _updateConnectionStatus(ConnectionStatus.connected(
          connectionId: _uuid.v4(),
          server: _config.server,
          database: _config.database,
          username: _config.username,
          responseTime: responseTime,
          sqlServerVersion: data['serverVersion'],
          connectionProtocol: data['protocol'],
          encryptionEnabled: _config.enableEncryption,
          isPooledConnection: true,
          pooledConnectionCount: _totalConnections,
          activeConnectionCount: _activeConnections.length,
        ));
      } else {
        throw Exception('Health check failed with status: ${response.statusCode}');
      }
    } catch (e) {
      final responseTime = DateTime.now().difference(startTime);
      _updateConnectionStatus(ConnectionStatus.failed(
        connectionId: _uuid.v4(),
        errorMessage: e.toString(),
        server: _config.server,
        database: _config.database,
        username: _config.username,
      ));
      _logger.e('Health check failed', error: e);
    }
  }

  void _updateConnectionStatus([ConnectionStatus? status]) {
    if (status != null) {
      _currentStatus = status;
    } else if (_currentStatus != null) {
      _currentStatus = _currentStatus!.copyWith(
        pooledConnectionCount: _totalConnections,
        activeConnectionCount: _activeConnections.length,
        lastHealthCheck: DateTime.now(),
      );
    }

    if (_currentStatus != null) {
      _statusController.add(_currentStatus!);
      _logger.d('Connection status updated: ${_currentStatus!.state}');
    }
  }

  /// Execute a SELECT query with optional caching
  Future<QueryResult<List<Map<String, dynamic>>>> select(
    String query, {
    List<SqlParameter> parameters = const [],
    Duration? timeout,
    bool useCache = false,
    Duration? cacheDuration,
  }) async {
    return _executeQuery(
      query: query,
      parameters: parameters,
      timeout: timeout,
      useCache: useCache,
      cacheDuration: cacheDuration,
      expectsResult: true,
    );
  }

  /// Execute an INSERT, UPDATE, or DELETE query
  Future<QueryResult<int>> execute(
    String query, {
    List<SqlParameter> parameters = const [],
    Duration? timeout,
  }) async {
    final result = await _executeQuery(
      query: query,
      parameters: parameters,
      timeout: timeout,
      expectsResult: false,
    );

    return QueryResult<int>(
      success: result.success,
      data: result.rowsAffected,
      rowsAffected: result.rowsAffected,
      executionTime: result.executionTime,
      error: result.error,
      errorCode: result.errorCode,
      sqlState: result.sqlState,
      metadata: result.metadata,
      warnings: result.warnings,
      queryId: result.queryId,
      connectionId: result.connectionId,
      timestamp: result.timestamp,
    );
  }

  /// Execute multiple queries in a batch
  Future<BatchQueryResult> executeBatch(
    List<String> queries, {
    List<List<SqlParameter>>? parameterSets,
    Duration? timeout,
    bool stopOnFirstError = true,
  }) async {
    final startTime = DateTime.now();
    final queryId = _uuid.v4();
    
    if (!_isOnline) {
      // Queue for offline processing
      for (int i = 0; i < queries.length; i++) {
        final operation = OfflineOperation(
          id: _uuid.v4(),
          type: 'batch',
          query: queries[i],
          parameters: parameterSets?[i] ?? [],
        );
        await _queueOfflineOperation(operation);
      }
      
      return BatchQueryResult.failure(
        error: 'Network offline, operations queued',
        queryId: queryId,
      );
    }

    PooledConnection? connection;
    try {
      connection = await _acquireConnection();
      
      final batchData = {
        'queries': queries.asMap().entries.map((entry) => {
          'index': entry.key,
          'sql': entry.value,
          'parameters': parameterSets?[entry.key]?.map((p) => p.toMap()).toList() ?? [],
        }).toList(),
        'stopOnFirstError': stopOnFirstError,
        'connectionConfig': _config.apiConfig['connectionConfig'],
        'timeout': (timeout ?? _config.commandTimeout).inSeconds,
      };

      final response = await _httpClient.post(
        '/query/batch',
        data: batchData,
        options: Options(
          sendTimeout: timeout ?? _config.commandTimeout,
          receiveTimeout: timeout ?? _config.commandTimeout,
        ),
      );

      final executionTime = DateTime.now().difference(startTime);
      
      if (response.statusCode == 200) {
        final data = response.data;
        final results = (data['results'] as List).map((r) => 
          QueryResult<dynamic>.fromMap(r.cast<String, dynamic>())
        ).toList();
        
        _totalQueries += queries.length;
        _successfulQueries += results.where((r) => r.success).length;
        _failedQueries += results.where((r) => !r.success).length;
        _totalResponseTime += executionTime;

        return BatchQueryResult.success(
          results: results,
          executionTime: executionTime,
          queryId: queryId,
          connectionId: connection.id,
        );
      } else {
        throw Exception('Batch execution failed with status: ${response.statusCode}');
      }
    } catch (e) {
      final executionTime = DateTime.now().difference(startTime);
      
      // Queue operations for retry if network error
      if (_isNetworkError(e)) {
        for (int i = 0; i < queries.length; i++) {
          final operation = OfflineOperation(
            id: _uuid.v4(),
            type: 'batch',
            query: queries[i],
            parameters: parameterSets?[i] ?? [],
          );
          await _queueOfflineOperation(operation);
        }
      }

      _totalQueries += queries.length;
      _failedQueries += queries.length;
      
      return BatchQueryResult.failure(
        error: e.toString(),
        executionTime: executionTime,
        queryId: queryId,
        connectionId: connection?.id,
      );
    } finally {
      if (connection != null) {
        _releaseConnection(connection);
      }
    }
  }

  /// Execute a stored procedure
  Future<StoredProcedureResult> executeStoredProcedure(
    String procedureName, {
    List<SqlParameter> parameters = const [],
    Duration? timeout,
  }) async {
    final startTime = DateTime.now();
    final queryId = _uuid.v4();
    
    if (!_isOnline) {
      final operation = OfflineOperation(
        id: _uuid.v4(),
        type: 'storedProcedure',
        query: procedureName,
        parameters: parameters,
      );
      await _queueOfflineOperation(operation);
      
      return StoredProcedureResult.failure(
        error: 'Network offline, operation queued',
        queryId: queryId,
      );
    }

    PooledConnection? connection;
    try {
      connection = await _acquireConnection();
      
      final requestData = {
        'procedureName': procedureName,
        'parameters': parameters.map((p) => p.toMap()).toList(),
        'connectionConfig': _config.apiConfig['connectionConfig'],
        'timeout': (timeout ?? _config.commandTimeout).inSeconds,
      };

      final response = await _httpClient.post(
        '/query/stored-procedure',
        data: requestData,
        options: Options(
          sendTimeout: timeout ?? _config.commandTimeout,
          receiveTimeout: timeout ?? _config.commandTimeout,
        ),
      );

      final executionTime = DateTime.now().difference(startTime);
      
      if (response.statusCode == 200) {
        final data = response.data;
        
        _totalQueries++;
        _successfulQueries++;
        _totalResponseTime += executionTime;

        return StoredProcedureResult.success(
          outputParameters: data['outputParameters']?.cast<String, dynamic>(),
          returnValue: data['returnValue'],
          resultSets: data['resultSets']?.cast<List<List<Map<String, dynamic>>>>(),
          rowsAffected: data['rowsAffected'] ?? 0,
          executionTime: executionTime,
          queryId: queryId,
          connectionId: connection.id,
        );
      } else {
        throw Exception('Stored procedure execution failed with status: ${response.statusCode}');
      }
    } catch (e) {
      final executionTime = DateTime.now().difference(startTime);
      
      if (_isNetworkError(e)) {
        final operation = OfflineOperation(
          id: _uuid.v4(),
          type: 'storedProcedure',
          query: procedureName,
          parameters: parameters,
        );
        await _queueOfflineOperation(operation);
      }

      _totalQueries++;
      _failedQueries++;
      
      return StoredProcedureResult.failure(
        error: e.toString(),
        executionTime: executionTime,
        queryId: queryId,
        connectionId: connection?.id,
      );
    } finally {
      if (connection != null) {
        _releaseConnection(connection);
      }
    }
  }

  /// Begin a database transaction
  Future<TransactionContext> beginTransaction({
    String isolationLevel = 'READ_COMMITTED',
    String? transactionName,
    Duration? timeout,
  }) async {
    final transactionId = _uuid.v4();
    final transaction = TransactionContext(
      id: transactionId,
      isolationLevel: isolationLevel,
      name: transactionName,
      timeout: timeout,
    );
    
    if (!_isOnline) {
      throw Exception('Cannot begin transaction while offline');
    }

    final connection = await _acquireConnection();
    connection.currentTransaction = transaction;
    _activeTransactions[transactionId] = transaction;
    
    try {
      final requestData = {
        'transactionId': transactionId,
        'isolationLevel': isolationLevel,
        'transactionName': transactionName,
        'connectionConfig': _config.apiConfig['connectionConfig'],
        'timeout': (timeout ?? _config.commandTimeout).inSeconds,
      };

      final response = await _httpClient.post(
        '/transaction/begin',
        data: requestData,
        options: Options(
          sendTimeout: timeout ?? _config.commandTimeout,
          receiveTimeout: timeout ?? _config.commandTimeout,
        ),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to begin transaction with status: ${response.statusCode}');
      }

      _logger.d('Transaction $transactionId started');
      return transaction;
    } catch (e) {
      _activeTransactions.remove(transactionId);
      connection.currentTransaction = null;
      _releaseConnection(connection);
      _logger.e('Failed to begin transaction $transactionId: $e');
      rethrow;
    }
  }

  /// Commit a transaction
  Future<void> commitTransaction(TransactionContext transaction) async {
    if (!transaction.isActive) {
      throw StateError('Transaction ${transaction.id} is not active');
    }
    
    try {
      final requestData = {
        'transactionId': transaction.id,
        'connectionConfig': _config.apiConfig['connectionConfig'],
      };

      final response = await _httpClient.post(
        '/transaction/commit',
        data: requestData,
        options: Options(
          sendTimeout: _config.commandTimeout,
          receiveTimeout: _config.commandTimeout,
        ),
      );

      if (response.statusCode == 200) {
        transaction.markCommitted();
        _logger.d('Transaction ${transaction.id} committed successfully');
      } else {
        throw Exception('Failed to commit transaction with status: ${response.statusCode}');
      }
    } finally {
      _cleanupTransaction(transaction);
    }
  }

  /// Rollback a transaction
  Future<void> rollbackTransaction(
    TransactionContext transaction, {
    String? savepointName,
  }) async {
    if (!transaction.isActive) {
      throw StateError('Transaction ${transaction.id} is not active');
    }
    
    try {
      final requestData = {
        'transactionId': transaction.id,
        'savepointName': savepointName,
        'connectionConfig': _config.apiConfig['connectionConfig'],
      };

      final response = await _httpClient.post(
        '/transaction/rollback',
        data: requestData,
        options: Options(
          sendTimeout: _config.commandTimeout,
          receiveTimeout: _config.commandTimeout,
        ),
      );

      if (response.statusCode == 200) {
        if (savepointName != null) {
          transaction.removeSavepoint(savepointName);
          _logger.d('Transaction ${transaction.id} rolled back to savepoint $savepointName');
        } else {
          transaction.markRolledBack();
          _logger.d('Transaction ${transaction.id} rolled back completely');
        }
      } else {
        throw Exception('Failed to rollback transaction with status: ${response.statusCode}');
      }
    } finally {
      if (savepointName == null) {
        _cleanupTransaction(transaction);
      }
    }
  }

  /// Create a savepoint within a transaction
  Future<void> createSavepoint(TransactionContext transaction, String savepointName) async {
    if (!transaction.isActive) {
      throw StateError('Transaction ${transaction.id} is not active');
    }
    
    final requestData = {
      'transactionId': transaction.id,
      'savepointName': savepointName,
      'connectionConfig': _config.apiConfig['connectionConfig'],
    };

    final response = await _httpClient.post(
      '/transaction/savepoint',
      data: requestData,
      options: Options(
        sendTimeout: _config.commandTimeout,
        receiveTimeout: _config.commandTimeout,
      ),
    );

    if (response.statusCode == 200) {
      transaction.addSavepoint(savepointName);
      _logger.d('Savepoint $savepointName created in transaction ${transaction.id}');
    } else {
      throw Exception('Failed to create savepoint with status: ${response.statusCode}');
    }
  }

  void _cleanupTransaction(TransactionContext transaction) {
    _activeTransactions.remove(transaction.id);
    
    // Find and release the connection
    final connection = _activeConnections.values
        .where((c) => c.currentTransaction?.id == transaction.id)
        .firstOrNull;
    
    if (connection != null) {
      connection.currentTransaction = null;
      _releaseConnection(connection);
    }
  }

  Future<QueryResult<dynamic>> _executeQuery({
    required String query,
    List<SqlParameter> parameters = const [],
    Duration? timeout,
    bool useCache = false,
    Duration? cacheDuration,
    bool expectsResult = true,
  }) async {
    final startTime = DateTime.now();
    final queryId = _uuid.v4();
    
    // Check cache if enabled
    if (useCache && expectsResult) {
      final cacheKey = _generateCacheKey(query, parameters);
      final cachedResult = await _getCachedResult(cacheKey);
      if (cachedResult != null) {
        _logger.d('Returning cached result for query');
        return cachedResult;
      }
    }

    if (!_isOnline) {
      // Queue for offline processing
      final operation = OfflineOperation(
        id: _uuid.v4(),
        type: 'execute',
        query: query,
        parameters: parameters,
      );
      await _queueOfflineOperation(operation);
      
      return QueryResult.failure(
        error: 'Network offline, operation queued',
        queryId: queryId,
      );
    }

    PooledConnection? connection;
    try {
      connection = await _acquireConnection();
      
      final requestData = {
        'sql': query,
        'parameters': parameters.map((p) => p.toMap()).toList(),
        'expectsResult': expectsResult,
        'connectionConfig': _config.apiConfig['connectionConfig'],
        'timeout': (timeout ?? _config.commandTimeout).inSeconds,
      };

      final response = await _httpClient.post(
        '/query/execute',
        data: requestData,
        options: Options(
          sendTimeout: timeout ?? _config.commandTimeout,
          receiveTimeout: timeout ?? _config.commandTimeout,
        ),
      );

      final executionTime = DateTime.now().difference(startTime);
      
      if (response.statusCode == 200) {
        final data = response.data;
        
        final result = QueryResult<dynamic>(
          success: true,
          data: data['data'],
          rowsAffected: data['rowsAffected'] ?? 0,
          executionTime: executionTime,
          metadata: data['metadata']?.cast<String, dynamic>(),
          warnings: (data['warnings'] as List<dynamic>?)?.cast<String>() ?? [],
          queryId: queryId,
          connectionId: connection.id,
          timestamp: DateTime.now(),
        );

        // Cache result if enabled
        if (useCache && expectsResult && result.hasData) {
          final cacheKey = _generateCacheKey(query, parameters);
          await _cacheResult(cacheKey, result, cacheDuration);
        }

        _totalQueries++;
        _successfulQueries++;
        _totalResponseTime += executionTime;
        
        return result;
      } else {
        throw Exception('Query execution failed with status: ${response.statusCode}');
      }
    } catch (e) {
      final executionTime = DateTime.now().difference(startTime);
      
      // Queue operation for retry if network error
      if (_isNetworkError(e)) {
        final operation = OfflineOperation(
          id: _uuid.v4(),
          type: 'execute',
          query: query,
          parameters: parameters,
        );
        await _queueOfflineOperation(operation);
      }

      _totalQueries++;
      _failedQueries++;
      
      return QueryResult.failure(
        error: e.toString(),
        executionTime: executionTime,
        queryId: queryId,
        connectionId: connection?.id,
      );
    } finally {
      if (connection != null) {
        _releaseConnection(connection);
      }
    }
  }

  bool _isNetworkError(dynamic error) {
    if (error is DioException) {
      return error.type == DioExceptionType.connectionTimeout ||
             error.type == DioExceptionType.sendTimeout ||
             error.type == DioExceptionType.receiveTimeout ||
             error.type == DioExceptionType.connectionError;
    }
    
    final errorString = error.toString().toLowerCase();
    return errorString.contains('network') ||
           errorString.contains('connection') ||
           errorString.contains('timeout') ||
           errorString.contains('socket');
  }

  String _generateCacheKey(String query, List<SqlParameter> parameters) {
    final parametersJson = jsonEncode(parameters.map((p) => p.toMap()).toList());
    return '${query.hashCode}_${parametersJson.hashCode}';
  }

  Future<QueryResult<dynamic>?> _getCachedResult(String cacheKey) async {
    if (_localDatabase == null) return null;
    
    try {
      final results = await _localDatabase!.query(
        'query_cache',
        where: 'key = ? AND (expires_at IS NULL OR expires_at > ?)',
        whereArgs: [cacheKey, DateTime.now().millisecondsSinceEpoch],
      );
      
      if (results.isNotEmpty) {
        final data = jsonDecode(results.first['value'] as String);
        return QueryResult<dynamic>.fromMap(data.cast<String, dynamic>());
      }
    } catch (e) {
      _logger.w('Failed to retrieve cached result: $e');
    }
    
    return null;
  }

  Future<void> _cacheResult(
    String cacheKey, 
    QueryResult<dynamic> result, 
    Duration? ttl,
  ) async {
    if (_localDatabase == null) return;
    
    try {
      final expiresAt = ttl != null 
          ? DateTime.now().add(ttl).millisecondsSinceEpoch 
          : null;
      
      await _localDatabase!.insert(
        'query_cache',
        {
          'key': cacheKey,
          'value': jsonEncode(result.toMap()),
          'created_at': DateTime.now().millisecondsSinceEpoch,
          'expires_at': expiresAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      
      // Clean up old cache entries if needed
      if (_queryCache.length > _maxCacheSize) {
        await _cleanupCache();
      }
    } catch (e) {
      _logger.w('Failed to cache result: $e');
    }
  }

  Future<void> _cleanupCache() async {
    if (_localDatabase == null) return;
    
    try {
      // Remove expired entries
      await _localDatabase!.delete(
        'query_cache',
        where: 'expires_at IS NOT NULL AND expires_at < ?',
        whereArgs: [DateTime.now().millisecondsSinceEpoch],
      );
      
      // Remove oldest entries if still over limit
      final count = Sqflite.firstIntValue(
        await _localDatabase!.rawQuery('SELECT COUNT(*) FROM query_cache')
      ) ?? 0;
      
      if (count > _maxCacheSize) {
        await _localDatabase!.delete(
          'query_cache',
          where: 'key IN (SELECT key FROM query_cache ORDER BY created_at ASC LIMIT ?)',
          whereArgs: [count - _maxCacheSize],
        );
      }
    } catch (e) {
      _logger.w('Failed to cleanup cache: $e');
    }
  }

  Future<void> _queueOfflineOperation(OfflineOperation operation) async {
    _offlineQueue.add(operation);
    
    if (_localDatabase != null) {
      try {
        await _localDatabase!.insert(
          'offline_operations',
          {
            'id': operation.id,
            'type': operation.type,
            'query_text': operation.query,
            'parameters': jsonEncode(operation.parameters.map((p) => p.toMap()).toList()),
            'priority': operation.priority,
            'retry_count': operation.retryCount,
            'max_retries': operation.maxRetries,
            'created_at': operation.createdAt.millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } catch (e) {
        _logger.w('Failed to persist offline operation: $e');
      }
    }
    
    _logger.d('Queued offline operation: ${operation.type} ${operation.id}');
  }

  Future<void> _loadOfflineOperations() async {
    if (_localDatabase == null) return;
    
    try {
      final results = await _localDatabase!.query(
        'offline_operations',
        orderBy: 'priority DESC, created_at ASC',
      );
      
      for (final row in results) {
        final operation = OfflineOperation.fromMap({
          'id': row['id'],
          'type': row['type'],
          'query': row['query_text'],
          'parameters': jsonDecode(row['parameters'] as String),
          'priority': row['priority'],
          'retryCount': row['retry_count'],
          'maxRetries': row['max_retries'],
          'createdAt': DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int).toIso8601String(),
        });
        
        _offlineQueue.add(operation);
      }
      
      _logger.i('Loaded ${_offlineQueue.length} offline operations');
    } catch (e) {
      _logger.e('Failed to load offline operations: $e');
    }
  }

  Future<void> _processOfflineQueue() async {
    if (!_isOnline || _offlineQueue.isEmpty) return;
    
    _logger.i('Processing ${_offlineQueue.length} offline operations');
    final operations = List<OfflineOperation>.from(_offlineQueue);
    _offlineQueue.clear();
    
    for (final operation in operations) {
      try {
        switch (operation.type) {
          case 'execute':
            await _executeQuery(
              query: operation.query,
              parameters: operation.parameters,
              expectsResult: false,
            );
            break;
          case 'storedProcedure':
            await executeStoredProcedure(
              operation.query,
              parameters: operation.parameters,
            );
            break;
          case 'batch':
            await execute(operation.query, parameters: operation.parameters);
            break;
        }
        
        // Remove from database
        await _removeOfflineOperation(operation.id);
        _logger.d('Processed offline operation: ${operation.id}');
        
      } catch (e) {
        _logger.w('Failed to process offline operation ${operation.id}: $e');
        
        if (operation.canRetry) {
          final retryOperation = operation.copyWith(retryCount: operation.retryCount + 1);
          _offlineQueue.add(retryOperation);
        } else {
          await _removeOfflineOperation(operation.id);
          _logger.e('Offline operation ${operation.id} exceeded max retries');
        }
      }
    }
  }

  Future<void> _removeOfflineOperation(String operationId) async {
    if (_localDatabase == null) return;
    
    try {
      await _localDatabase!.delete(
        'offline_operations',
        where: 'id = ?',
        whereArgs: [operationId],
      );
    } catch (e) {
      _logger.w('Failed to remove offline operation from database: $e');
    }
  }

  /// Get database statistics
  Map<String, dynamic> getStatistics() {
    final avgResponseTime = _totalQueries > 0 
        ? _totalResponseTime.inMilliseconds / _totalQueries 
        : 0.0;
    
    return {
      'totalQueries': _totalQueries,
      'successfulQueries': _successfulQueries,
      'failedQueries': _failedQueries,
      'successRate': _totalQueries > 0 ? (_successfulQueries / _totalQueries) * 100 : 0.0,
      'averageResponseTime': avgResponseTime,
      'totalConnections': _totalConnections,
      'activeConnections': _activeConnections.length,
      'availableConnections': _availableConnections.length,
      'activeTransactions': _activeTransactions.length,
      'queuedOperations': _offlineQueue.length,
      'isOnline': _isOnline,
      'isConnected': isConnected,
    };
  }

  /// Clear all caches
  Future<void> clearCaches() async {
    _queryCache.clear();
    
    if (_localDatabase != null) {
      try {
        await _localDatabase!.delete('query_cache');
        _logger.i('Cleared query cache');
      } catch (e) {
        _logger.w('Failed to clear database cache: $e');
      }
    }
  }

  /// Dispose of the service
  Future<void> dispose() async {
    _logger.i('Disposing DatabaseService');
    
    // Cancel timers
    _healthCheckTimer?.cancel();
    _connectionCleanupTimer?.cancel();
    
    // Cancel connectivity subscription
    await _connectivitySubscription?.cancel();
    
    // Close status stream
    await _statusController.close();
    
    // Clear connection pool
    _availableConnections.clear();
    _activeConnections.clear();
    
    // Close local database
    await _localDatabase?.close();
    
    _logger.i('DatabaseService disposed');
  }
}