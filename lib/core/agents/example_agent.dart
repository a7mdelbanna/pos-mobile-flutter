import 'dart:async';
import 'dart:math';
import '../interfaces/i_health_check.dart';
import '../services/message_bus.dart';
import 'base_agent.dart';
import 'agent_state.dart';

/// Example implementation of a database agent
class DatabaseAgent extends BaseAgent {
  DatabaseAgent({
    MessageBus? messageBus,
  }) : super(
         agentName: 'Database Agent',
         agentType: 'database',
         priority: AgentPriority.critical,
         dependencies: [], // No dependencies for database
         messageBus: messageBus,
       );

  // Simulated database connection
  bool _isConnected = false;
  final Random _random = Random();

  @override
  List<String> get subscribedTopics => [
    'database.query',
    'database.insert',
    'database.update',
    'database.delete',
    'database.transaction',
  ];

  @override
  Future<void> onInitialize() async {
    logActivity('Initializing database connection...');
    
    // Simulate database connection setup
    await Future.delayed(const Duration(seconds: 1));
    
    // Simulate occasional connection failures
    if (_random.nextDouble() < 0.1) {
      throw Exception('Failed to connect to database');
    }
    
    _isConnected = true;
    logActivity('Database connection established');
  }

  @override
  Future<void> onStart() async {
    logActivity('Database agent started and ready to accept queries');
  }

  @override
  Future<void> onStop() async {
    logActivity('Stopping database agent...');
    _isConnected = false;
  }

  @override
  Future<void> onDispose() async {
    logActivity('Disposing database agent resources');
    _isConnected = false;
  }

  @override
  Future<Map<String, dynamic>?> onHandleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  ) async {
    if (!_isConnected) {
      throw StateError('Database is not connected');
    }

    switch (messageType) {
      case 'database.query':
        return await _handleQuery(data);
      
      case 'database.insert':
        return await _handleInsert(data);
      
      case 'database.update':
        return await _handleUpdate(data);
      
      case 'database.delete':
        return await _handleDelete(data);
      
      case 'database.transaction':
        return await _handleTransaction(data);
      
      default:
        throw ArgumentError('Unknown message type: $messageType');
    }
  }

  @override
  Future<HealthResult> onPerformHealthCheck() async {
    final startTime = DateTime.now();
    
    try {
      if (!_isConnected) {
        return HealthResult.critical(
          responseTime: Duration.zero,
          reason: 'Database not connected',
          recommendations: ['Check database connection', 'Restart database service'],
        );
      }

      // Simulate health check query
      await Future.delayed(Duration(milliseconds: _random.nextInt(100) + 10));
      
      // Simulate occasional health issues
      if (_random.nextDouble() < 0.05) {
        return HealthResult.degraded(
          responseTime: DateTime.now().difference(startTime),
          details: {'connectionPool': 'degraded', 'queryTime': 'slow'},
          recommendations: ['Monitor connection pool', 'Check query performance'],
          score: 0.7,
        );
      }

      return HealthResult.healthy(
        responseTime: DateTime.now().difference(startTime),
        details: {
          'connectionPool': 'healthy',
          'activeConnections': _random.nextInt(10) + 1,
          'queryTime': 'fast',
        },
      );
      
    } catch (e) {
      return HealthResult.fromError(
        error: e,
        responseTime: DateTime.now().difference(startTime),
      );
    }
  }

  Future<Map<String, dynamic>> _handleQuery(Map<String, dynamic> data) async {
    final query = data['query'] as String?;
    if (query == null) {
      throw ArgumentError('Query is required');
    }

    logActivity('Executing query: $query');
    
    // Simulate query execution
    await Future.delayed(Duration(milliseconds: _random.nextInt(100) + 10));
    
    // Simulate occasional query failures
    if (_random.nextDouble() < 0.02) {
      throw Exception('Query execution failed: Timeout');
    }
    
    return {
      'success': true,
      'results': [
        {'id': 1, 'name': 'Sample Data 1'},
        {'id': 2, 'name': 'Sample Data 2'},
      ],
      'rowCount': 2,
      'executionTime': _random.nextInt(50) + 10,
    };
  }

  Future<Map<String, dynamic>> _handleInsert(Map<String, dynamic> data) async {
    final table = data['table'] as String?;
    final values = data['values'] as Map<String, dynamic>?;
    
    if (table == null || values == null) {
      throw ArgumentError('Table and values are required');
    }

    logActivity('Inserting into table: $table');
    
    // Simulate insert operation
    await Future.delayed(Duration(milliseconds: _random.nextInt(50) + 5));
    
    return {
      'success': true,
      'insertedId': _random.nextInt(1000) + 1,
      'rowsAffected': 1,
    };
  }

  Future<Map<String, dynamic>> _handleUpdate(Map<String, dynamic> data) async {
    final table = data['table'] as String?;
    final values = data['values'] as Map<String, dynamic>?;
    final where = data['where'] as Map<String, dynamic>?;
    
    if (table == null || values == null || where == null) {
      throw ArgumentError('Table, values, and where clause are required');
    }

    logActivity('Updating table: $table');
    
    // Simulate update operation
    await Future.delayed(Duration(milliseconds: _random.nextInt(30) + 5));
    
    return {
      'success': true,
      'rowsAffected': _random.nextInt(5) + 1,
    };
  }

  Future<Map<String, dynamic>> _handleDelete(Map<String, dynamic> data) async {
    final table = data['table'] as String?;
    final where = data['where'] as Map<String, dynamic>?;
    
    if (table == null || where == null) {
      throw ArgumentError('Table and where clause are required');
    }

    logActivity('Deleting from table: $table');
    
    // Simulate delete operation
    await Future.delayed(Duration(milliseconds: _random.nextInt(20) + 5));
    
    return {
      'success': true,
      'rowsAffected': _random.nextInt(3) + 1,
    };
  }

  Future<Map<String, dynamic>> _handleTransaction(Map<String, dynamic> data) async {
    final operations = data['operations'] as List<Map<String, dynamic>>?;
    
    if (operations == null || operations.isEmpty) {
      throw ArgumentError('Transaction operations are required');
    }

    logActivity('Executing transaction with ${operations.length} operations');
    
    // Simulate transaction execution
    await Future.delayed(Duration(milliseconds: _random.nextInt(200) + 50));
    
    // Simulate occasional transaction failures
    if (_random.nextDouble() < 0.03) {
      throw Exception('Transaction failed: Deadlock detected');
    }
    
    return {
      'success': true,
      'operationsExecuted': operations.length,
      'transactionId': _random.nextInt(10000) + 1,
    };
  }
}

/// Example implementation of a UI agent that depends on database
class UIAgent extends BaseAgent {
  UIAgent({
    MessageBus? messageBus,
  }) : super(
         agentName: 'UI Agent',
         agentType: 'ui',
         priority: AgentPriority.high,
         dependencies: ['database'], // Depends on database agent
         messageBus: messageBus,
       );

  @override
  List<String> get subscribedTopics => [
    'ui.render',
    'ui.update',
    'ui.refresh',
    'ui.navigate',
  ];

  @override
  Future<void> onInitialize() async {
    logActivity('Initializing UI components...');
    
    // Simulate UI initialization
    await Future.delayed(const Duration(milliseconds: 500));
    
    logActivity('UI components initialized');
  }

  @override
  Future<void> onStart() async {
    logActivity('UI agent started and ready to handle UI operations');
  }

  @override
  Future<void> onStop() async {
    logActivity('Stopping UI agent...');
  }

  @override
  Future<void> onDispose() async {
    logActivity('Disposing UI agent resources');
  }

  @override
  Future<Map<String, dynamic>?> onHandleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  ) async {
    switch (messageType) {
      case 'ui.render':
        return await _handleRender(data);
      
      case 'ui.update':
        return await _handleUpdate(data);
      
      case 'ui.refresh':
        return await _handleRefresh(data);
      
      case 'ui.navigate':
        return await _handleNavigate(data);
      
      default:
        throw ArgumentError('Unknown message type: $messageType');
    }
  }

  @override
  Future<HealthResult> onPerformHealthCheck() async {
    final startTime = DateTime.now();
    
    try {
      // Simulate UI health check
      await Future.delayed(const Duration(milliseconds: 10));
      
      final details = {
        'componentsLoaded': true,
        'renderingPerformance': 'good',
        'memoryUsage': 'normal',
      };
      
      return HealthResult.healthy(
        responseTime: DateTime.now().difference(startTime),
        details: details,
      );
      
    } catch (e) {
      return HealthResult.fromError(
        error: e,
        responseTime: DateTime.now().difference(startTime),
      );
    }
  }

  Future<Map<String, dynamic>> _handleRender(Map<String, dynamic> data) async {
    final component = data['component'] as String?;
    if (component == null) {
      throw ArgumentError('Component is required');
    }

    logActivity('Rendering component: $component');
    
    // Simulate component rendering
    await Future.delayed(const Duration(milliseconds: 100));
    
    return {
      'success': true,
      'component': component,
      'renderTime': 100,
    };
  }

  Future<Map<String, dynamic>> _handleUpdate(Map<String, dynamic> data) async {
    final component = data['component'] as String?;
    final updateData = data['data'] as Map<String, dynamic>?;
    
    if (component == null) {
      throw ArgumentError('Component is required');
    }

    logActivity('Updating component: $component');
    
    // Simulate component update
    await Future.delayed(const Duration(milliseconds: 50));
    
    return {
      'success': true,
      'component': component,
      'updated': true,
    };
  }

  Future<Map<String, dynamic>> _handleRefresh(Map<String, dynamic> data) async {
    logActivity('Refreshing UI...');
    
    // Simulate UI refresh - this might require database data
    final response = await sendRequest(
      topic: 'database.query',
      data: {'query': 'SELECT * FROM ui_state'},
    );
    
    if (response == null) {
      throw Exception('Failed to get UI state from database');
    }
    
    return {
      'success': true,
      'refreshed': true,
      'dataLoaded': response.data['rowCount'] ?? 0,
    };
  }

  Future<Map<String, dynamic>> _handleNavigate(Map<String, dynamic> data) async {
    final route = data['route'] as String?;
    if (route == null) {
      throw ArgumentError('Route is required');
    }

    logActivity('Navigating to: $route');
    
    // Simulate navigation
    await Future.delayed(const Duration(milliseconds: 30));
    
    return {
      'success': true,
      'route': route,
      'navigated': true,
    };
  }
}