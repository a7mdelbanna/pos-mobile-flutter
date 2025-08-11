import 'dart:async';
import 'dart:convert';
import 'package:logger/logger.dart';

import '../../data/models/query_result.dart';
import '../../data/models/database_config.dart';
import '../../data/models/connection_status.dart';
import '../services/database_service.dart';
import 'demo_data.dart';

/// Mock database service for demo purposes
class MockDatabaseService implements DatabaseService {
  MockDatabaseService({Logger? logger})
      : _logger = logger ?? Logger();

  final Logger _logger;
  final StreamController<ConnectionStatus> _connectionController = 
      StreamController<ConnectionStatus>.broadcast();
  
  bool _isConnected = false;
  bool _isInitialized = false;
  DatabaseConfig? _config;

  @override
  Stream<ConnectionStatus> get connectionStream => _connectionController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  DatabaseConfig? get currentConfig => _config;

  @override
  Future<void> initialize({DatabaseConfig? config}) async {
    if (_isInitialized) return;

    _logger.i('Initializing MockDatabaseService');
    
    _config = config ?? DatabaseConfig(
      server: 'mock-server',
      database: 'MockPOSDatabase',
      username: 'mock_user',
      password: 'mock_password',
      port: 1433,
      enableSSL: false,
      connectionTimeout: 30,
    );

    // Simulate initialization delay
    await Future.delayed(const Duration(milliseconds: 800));
    
    _isInitialized = true;
    _logger.i('MockDatabaseService initialized successfully');
  }

  @override
  Future<bool> connect({DatabaseConfig? config}) async {
    try {
      _logger.i('Mock database connection attempt');

      if (config != null) {
        _config = config;
      }

      // Simulate connection delay
      await Future.delayed(const Duration(milliseconds: 1000));

      _isConnected = true;
      _connectionController.add(ConnectionStatus.connected('Mock database connected'));

      _logger.i('Mock database connected successfully');
      return true;

    } catch (e, stackTrace) {
      _logger.e('Mock database connection error', error: e, stackTrace: stackTrace);
      _isConnected = false;
      _connectionController.add(ConnectionStatus.error('Mock connection failed: $e'));
      return false;
    }
  }

  @override
  Future<void> disconnect() async {
    try {
      _logger.i('Mock database disconnection');

      // Simulate disconnection delay
      await Future.delayed(const Duration(milliseconds: 300));

      _isConnected = false;
      _connectionController.add(ConnectionStatus.disconnected('Mock database disconnected'));

      _logger.i('Mock database disconnected');

    } catch (e, stackTrace) {
      _logger.e('Mock database disconnection error', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<QueryResult> query(String sql, [List<dynamic>? parameters]) async {
    try {
      _logger.d('Mock query: $sql, params: $parameters');

      if (!_isConnected) {
        throw Exception('Database not connected');
      }

      // Simulate query delay
      await Future.delayed(const Duration(milliseconds: 200));

      // Parse mock queries and return appropriate demo data
      return _handleMockQuery(sql, parameters);

    } catch (e, stackTrace) {
      _logger.e('Mock query error', error: e, stackTrace: stackTrace);
      return QueryResult.error('Mock query failed: $e');
    }
  }

  @override
  Future<QueryResult> insert(String table, Map<String, dynamic> data) async {
    try {
      _logger.d('Mock insert: $table, data: $data');

      if (!_isConnected) {
        throw Exception('Database not connected');
      }

      // Simulate insert delay
      await Future.delayed(const Duration(milliseconds: 300));

      // For demo purposes, always succeed
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      
      return QueryResult.success(
        data: [{'id': id, 'affected_rows': 1}],
        message: 'Mock insert successful',
      );

    } catch (e, stackTrace) {
      _logger.e('Mock insert error', error: e, stackTrace: stackTrace);
      return QueryResult.error('Mock insert failed: $e');
    }
  }

  @override
  Future<QueryResult> update(
    String table,
    Map<String, dynamic> data, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    try {
      _logger.d('Mock update: $table, data: $data, where: $where, args: $whereArgs');

      if (!_isConnected) {
        throw Exception('Database not connected');
      }

      // Simulate update delay
      await Future.delayed(const Duration(milliseconds: 250));

      // For demo purposes, always succeed
      return QueryResult.success(
        data: [{'affected_rows': 1}],
        message: 'Mock update successful',
      );

    } catch (e, stackTrace) {
      _logger.e('Mock update error', error: e, stackTrace: stackTrace);
      return QueryResult.error('Mock update failed: $e');
    }
  }

  @override
  Future<QueryResult> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    try {
      _logger.d('Mock delete: $table, where: $where, args: $whereArgs');

      if (!_isConnected) {
        throw Exception('Database not connected');
      }

      // Simulate delete delay
      await Future.delayed(const Duration(milliseconds: 200));

      // For demo purposes, always succeed
      return QueryResult.success(
        data: [{'affected_rows': 1}],
        message: 'Mock delete successful',
      );

    } catch (e, stackTrace) {
      _logger.e('Mock delete error', error: e, stackTrace: stackTrace);
      return QueryResult.error('Mock delete failed: $e');
    }
  }

  @override
  Future<QueryResult> execute(String sql, [List<dynamic>? parameters]) async {
    try {
      _logger.d('Mock execute: $sql, params: $parameters');

      if (!_isConnected) {
        throw Exception('Database not connected');
      }

      // Simulate execution delay
      await Future.delayed(const Duration(milliseconds: 150));

      // For demo purposes, always succeed
      return QueryResult.success(
        data: [{'result': 'success'}],
        message: 'Mock execution successful',
      );

    } catch (e, stackTrace) {
      _logger.e('Mock execute error', error: e, stackTrace: stackTrace);
      return QueryResult.error('Mock execute failed: $e');
    }
  }

  @override
  Future<QueryResult> transaction(List<String> statements) async {
    try {
      _logger.d('Mock transaction: ${statements.length} statements');

      if (!_isConnected) {
        throw Exception('Database not connected');
      }

      // Simulate transaction delay
      await Future.delayed(const Duration(milliseconds: 500));

      // For demo purposes, always succeed
      return QueryResult.success(
        data: [{'statements_executed': statements.length}],
        message: 'Mock transaction successful',
      );

    } catch (e, stackTrace) {
      _logger.e('Mock transaction error', error: e, stackTrace: stackTrace);
      return QueryResult.error('Mock transaction failed: $e');
    }
  }

  @override
  Future<bool> testConnection({DatabaseConfig? config}) async {
    try {
      _logger.d('Mock connection test');

      // Simulate test delay
      await Future.delayed(const Duration(milliseconds: 500));

      // For demo purposes, always succeed
      return true;

    } catch (e, stackTrace) {
      _logger.e('Mock connection test error', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await disconnect();
      await _connectionController.close();
      _logger.i('MockDatabaseService disposed');
    } catch (e) {
      _logger.e('Error disposing MockDatabaseService: $e');
    }
  }

  // Private helper method to handle mock queries
  QueryResult _handleMockQuery(String sql, List<dynamic>? parameters) {
    final sqlLower = sql.toLowerCase().trim();

    // Handle user queries
    if (sqlLower.contains('from users')) {
      if (parameters != null && parameters.isNotEmpty) {
        // Specific user query
        final username = parameters.first.toString();
        final user = DemoData.getUserByUsername(username);
        if (user != null) {
          return QueryResult.success(
            data: [user.toMap()],
            message: 'User found',
          );
        }
        return QueryResult.success(data: [], message: 'User not found');
      } else {
        // All users query
        return QueryResult.success(
          data: DemoData.users.map((u) => u.toMap()).toList(),
          message: 'Users retrieved',
        );
      }
    }

    // Handle product queries
    if (sqlLower.contains('from products')) {
      if (parameters != null && parameters.isNotEmpty) {
        // Specific product query
        final param = parameters.first.toString();
        Product? product = DemoData.getProductByBarcode(param);
        product ??= DemoData.getProductById(param);
        
        if (product != null) {
          return QueryResult.success(
            data: [product.toMap()],
            message: 'Product found',
          );
        }
        return QueryResult.success(data: [], message: 'Product not found');
      } else {
        // All products query
        return QueryResult.success(
          data: DemoData.products.map((p) => p.toMap()).toList(),
          message: 'Products retrieved',
        );
      }
    }

    // Handle inventory counts
    if (sqlLower.contains('from inventorycounts') || sqlLower.contains('inventory_counts')) {
      return QueryResult.success(
        data: DemoData.inventoryCounts.map((c) => c.toMap()).toList(),
        message: 'Inventory counts retrieved',
      );
    }

    // Handle purchase bills
    if (sqlLower.contains('from purchasebills') || sqlLower.contains('purchase_bills')) {
      return QueryResult.success(
        data: DemoData.purchaseBills.map((b) => b.toMap()).toList(),
        message: 'Purchase bills retrieved',
      );
    }

    // Handle device license queries
    if (sqlLower.contains('from devicelicenses') || sqlLower.contains('device_licenses')) {
      return QueryResult.success(
        data: [DemoData.deviceLicense.toMap()],
        message: 'Device license retrieved',
      );
    }

    // Handle reports/analytics queries
    if (sqlLower.contains('count(') || sqlLower.contains('sum(') || 
        sqlLower.contains('group by') || sqlLower.contains('analytics')) {
      return _generateMockAnalyticsData(sql);
    }

    // Default success for any other query
    return QueryResult.success(
      data: [{'result': 'mock_data', 'query': sql}],
      message: 'Mock query executed successfully',
    );
  }

  // Generate mock analytics data for reports
  QueryResult _generateMockAnalyticsData(String sql) {
    final mockData = <Map<String, dynamic>>[];
    
    if (sql.toLowerCase().contains('sales')) {
      mockData.addAll([
        {'period': 'today', 'total_sales': 2450.75, 'transaction_count': 45},
        {'period': 'week', 'total_sales': 12890.50, 'transaction_count': 298},
        {'period': 'month', 'total_sales': 54230.25, 'transaction_count': 1247},
      ]);
    } else if (sql.toLowerCase().contains('stock') || sql.toLowerCase().contains('inventory')) {
      mockData.addAll([
        {'category': 'Beverages', 'total_items': 285, 'total_value': 2580.50},
        {'category': 'Dairy', 'total_items': 138, 'total_value': 1890.25},
        {'category': 'Bakery', 'total_items': 95, 'total_value': 1250.75},
        {'category': 'Fresh Produce', 'total_items': 200, 'total_value': 890.50},
      ]);
    } else {
      mockData.add({'count': 42, 'total': 1337.50});
    }

    return QueryResult.success(
      data: mockData,
      message: 'Mock analytics data generated',
    );
  }

  // Additional helper methods for specific demo operations
  Future<List<Product>> getProducts({String? category, String? searchTerm}) async {
    await Future.delayed(const Duration(milliseconds: 150));

    var products = DemoData.products.where((p) => p.isActive).toList();

    if (category != null && category.isNotEmpty) {
      products = products.where((p) => p.category.toLowerCase().contains(category.toLowerCase())).toList();
    }

    if (searchTerm != null && searchTerm.isNotEmpty) {
      products = products.where((p) => 
        p.name.toLowerCase().contains(searchTerm.toLowerCase()) ||
        p.barcode.contains(searchTerm) ||
        p.brand.toLowerCase().contains(searchTerm.toLowerCase())
      ).toList();
    }

    return products;
  }

  Future<Product?> getProductByBarcode(String barcode) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return DemoData.getProductByBarcode(barcode);
  }

  Future<List<InventoryCount>> getInventoryCounts({CountStatus? status}) async {
    await Future.delayed(const Duration(milliseconds: 100));

    var counts = DemoData.inventoryCounts;

    if (status != null) {
      counts = counts.where((c) => c.status == status).toList();
    }

    return counts;
  }

  Future<List<PurchaseBill>> getPurchaseBills({BillStatus? status}) async {
    await Future.delayed(const Duration(milliseconds: 100));

    var bills = DemoData.purchaseBills;

    if (status != null) {
      bills = bills.where((b) => b.status == status).toList();
    }

    return bills;
  }

  Future<ReportsData> getReportsData() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return DemoData.reportsData;
  }
}