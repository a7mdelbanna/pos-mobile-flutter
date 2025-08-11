import 'dart:async';
import 'dart:math';

import 'package:logger/logger.dart';
import 'package:dio/dio.dart';

import '../interfaces/i_agent.dart';
import '../interfaces/i_health_check.dart';
import '../interfaces/i_message_handler.dart';
import '../services/message_bus.dart';
import '../services/database_service.dart';
import 'base_agent.dart';
import 'agent_state.dart';
import '../../data/models/database_config.dart';
import '../../data/models/query_result.dart';
import '../../data/models/connection_status.dart';

/// SQL Server Network Manager Agent
/// 
/// This agent manages SQL Server database connections for a Flutter POS mobile application.
/// It provides:
/// - Connection pooling with configurable min/max connections
/// - Automatic reconnection with exponential backoff
/// - Connection health monitoring and diagnostics
/// - Query timeout management and SQL injection prevention
/// - Transaction support with proper rollback handling
/// - Offline operation queuing and failover to cached data
/// - Comprehensive error handling and recovery mechanisms
/// 
/// The agent uses a REST API bridge pattern to communicate with SQL Server
/// since Flutter doesn't have native SQL Server support.
class SqlServerNetworkManagerAgent extends BaseAgent {
  SqlServerNetworkManagerAgent({
    required DatabaseConfig config,
    MessageBus? messageBus,
    Logger? logger,
  }) : _config = config,
       super(
         agentName: 'SQL Server Network Manager',
         agentType: 'DatabaseNetworkManager',
         priority: AgentPriority.critical,
         dependencies: const [],
         messageBus: messageBus,
         logger: logger,
         healthConfig: HealthCheckConfig.critical(),
       );

  final DatabaseConfig _config;
  DatabaseService? _databaseService;
  StreamSubscription<ConnectionStatus>? _statusSubscription;
  Timer? _reconnectionTimer;
  int _reconnectionAttempts = 0;
  static const int _maxReconnectionAttempts = 10;
  
  // Performance monitoring
  final List<Duration> _recentResponseTimes = [];
  static const int _maxResponseTimeHistory = 100;
  DateTime? _lastSuccessfulConnection;
  int _totalConnectionAttempts = 0;
  int _successfulConnectionAttempts = 0;

  // Circuit breaker for connection attempts
  bool _connectionCircuitOpen = false;
  DateTime? _circuitOpenTime;
  static const Duration _circuitBreakerTimeout = Duration(minutes: 5);
  
  // Message topics this agent handles
  @override
  List<String> get subscribedTopics => [
    'database.query',
    'database.execute',
    'database.batch',
    'database.stored_procedure',
    'database.transaction.begin',
    'database.transaction.commit',
    'database.transaction.rollback',
    'database.connection.test',
    'database.connection.status',
    'database.statistics',
    'database.cache.clear',
    'system.network.changed',
    'system.config.update',
  ];

  DatabaseService get databaseService {
    if (_databaseService == null) {
      throw StateError('Database service not initialized');
    }
    return _databaseService!;
  }

  bool get isConnected => _databaseService?.isConnected ?? false;
  bool get isOnline => _databaseService?.isOnline ?? false;
  ConnectionStatus? get connectionStatus => _databaseService?.currentStatus;
  
  @override
  Future<void> onInitialize() async {
    logActivity('Initializing SQL Server Network Manager Agent');
    
    // Validate configuration
    if (!_config.isValid) {
      final errors = _config.validationErrors;
      throw Exception('Invalid database configuration: ${errors.join(', ')}');
    }
    
    // Initialize database service
    _databaseService = DatabaseService(
      config: _config,
      logger: _logger,
      httpClient: _createHttpClient(),
    );
    
    // Subscribe to connection status changes
    _statusSubscription = _databaseService!.statusStream.listen(
      _handleConnectionStatusChange,
      onError: (error, stackTrace) {
        _logger.e('Connection status stream error', error: error, stackTrace: stackTrace);
      },
    );
    
    logActivity('SQL Server Network Manager Agent initialized successfully');
  }

  @override
  Future<void> onStart() async {
    logActivity('Starting SQL Server Network Manager Agent');
    
    // Test initial connection
    await _attemptConnection();
    
    // Start periodic connection validation
    _startPeriodicValidation();
    
    logActivity('SQL Server Network Manager Agent started successfully');
  }

  @override
  Future<void> onStop() async {
    logActivity('Stopping SQL Server Network Manager Agent');
    
    // Cancel reconnection timer
    _reconnectionTimer?.cancel();
    _reconnectionTimer = null;
    
    // Cancel status subscription
    await _statusSubscription?.cancel();
    _statusSubscription = null;
    
    logActivity('SQL Server Network Manager Agent stopped successfully');
  }

  @override
  Future<void> onDispose() async {
    logActivity('Disposing SQL Server Network Manager Agent');
    
    // Dispose database service
    await _databaseService?.dispose();
    _databaseService = null;
    
    logActivity('SQL Server Network Manager Agent disposed successfully');
  }

  @override
  Future<Map<String, dynamic>?> onHandleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  ) async {
    logActivity('Handling message: $messageType', level: Level.debug);
    
    try {
      switch (messageType) {
        case 'database.query':
          return await _handleQueryMessage(data);
          
        case 'database.execute':
          return await _handleExecuteMessage(data);
          
        case 'database.batch':
          return await _handleBatchMessage(data);
          
        case 'database.stored_procedure':
          return await _handleStoredProcedureMessage(data);
          
        case 'database.transaction.begin':
          return await _handleBeginTransactionMessage(data);
          
        case 'database.transaction.commit':
          return await _handleCommitTransactionMessage(data);
          
        case 'database.transaction.rollback':
          return await _handleRollbackTransactionMessage(data);
          
        case 'database.connection.test':
          return await _handleConnectionTestMessage(data);
          
        case 'database.connection.status':
          return await _handleConnectionStatusMessage(data);
          
        case 'database.statistics':
          return await _handleStatisticsMessage(data);
          
        case 'database.cache.clear':
          return await _handleClearCacheMessage(data);
          
        case 'system.network.changed':
          return await _handleNetworkChangedMessage(data);
          
        case 'system.config.update':
          return await _handleConfigUpdateMessage(data);
          
        default:
          logActivity('Unknown message type: $messageType', level: Level.warning);
          return {'error': 'Unknown message type: $messageType'};
      }
    } catch (e, stackTrace) {
      _logger.e('Error handling message $messageType', error: e, stackTrace: stackTrace);
      return {
        'error': e.toString(),
        'messageType': messageType,
        'correlationId': correlationId,
      };
    }
  }

  @override
  Future<HealthResult> onPerformHealthCheck() async {
    final startTime = DateTime.now();
    
    try {
      // Check if database service is initialized
      if (_databaseService == null) {
        return HealthResult.critical(
          responseTime: DateTime.now().difference(startTime),
          reason: 'Database service not initialized',
          recommendations: ['Restart the agent', 'Check configuration'],
        );
      }
      
      // Check connection status
      final status = _databaseService!.currentStatus;
      if (status == null) {
        return HealthResult.unhealthy(
          responseTime: DateTime.now().difference(startTime),
          reason: 'No connection status available',
          recommendations: ['Wait for connection attempt', 'Check network connectivity'],
        );
      }
      
      if (!status.isUsable) {
        return HealthResult.unhealthy(
          responseTime: DateTime.now().difference(startTime),
          reason: 'Database connection not usable: ${status.state}',
          details: {
            'connectionState': status.state.name,
            'errorMessage': status.errorMessage,
            'retryCount': status.retryCount,
            'retriesExhausted': status.retriesExhausted,
          },
          recommendations: _getConnectionRecommendations(status),
        );
      }
      
      // Perform a simple health query
      final result = await _databaseService!.select(
        'SELECT 1 as HealthCheck',
        timeout: const Duration(seconds: 5),
      );
      
      final responseTime = DateTime.now().difference(startTime);
      _recordResponseTime(responseTime);
      
      if (result.success) {
        final healthScore = _calculateHealthScore(responseTime, status);
        
        return HealthResult(
          status: _getHealthStatus(healthScore),
          timestamp: DateTime.now(),
          responseTime: responseTime,
          details: {
            'connectionState': status.state.name,
            'connectionHealth': status.health.name,
            'responseTime': responseTime.inMilliseconds,
            'activeConnections': _databaseService!.activeConnections,
            'totalConnections': _databaseService!.totalConnections,
            'isOnline': _databaseService!.isOnline,
            'queuedOperations': _databaseService!.queuedOperations,
            'averageResponseTime': _getAverageResponseTime(),
            'connectionUptime': status.uptime?.inSeconds,
          },
          score: healthScore,
        );
      } else {
        return HealthResult.unhealthy(
          responseTime: responseTime,
          reason: 'Health check query failed: ${result.friendlyError}',
          details: {
            'error': result.error,
            'errorCode': result.errorCode,
            'isRecoverable': result.isRecoverable,
          },
          recommendations: result.isRecoverable 
              ? ['Retry the operation', 'Check network connectivity']
              : ['Check database permissions', 'Verify connection configuration'],
        );
      }
    } catch (e, stackTrace) {
      return HealthResult.fromError(
        error: e,
        responseTime: DateTime.now().difference(startTime),
        stackTrace: stackTrace,
      );
    }
  }

  Dio _createHttpClient() {
    final dio = Dio();
    
    // Configure timeouts
    dio.options.connectTimeout = _config.connectionTimeout;
    dio.options.receiveTimeout = _config.apiTimeout;
    dio.options.sendTimeout = _config.apiTimeout;
    
    // Add request ID interceptor
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['X-Request-ID'] = _uuid.v4();
          options.headers['X-Agent-ID'] = agentId;
          handler.next(options);
        },
        onError: (error, handler) {
          // Log detailed error information
          _logger.e('HTTP request failed: ${error.message}', 
                   error: error, 
                   stackTrace: error.stackTrace);
          handler.next(error);
        },
      ),
    );
    
    return dio;
  }

  Future<void> _attemptConnection() async {
    if (_connectionCircuitOpen) {
      if (_shouldCloseCircuit()) {
        _closeCircuit();
      } else {
        logActivity('Connection circuit breaker is open, skipping connection attempt');
        return;
      }
    }
    
    _totalConnectionAttempts++;
    logActivity('Attempting database connection (attempt $_totalConnectionAttempts)');
    
    try {
      // The database service will automatically attempt connection during initialization
      // We just need to wait for the status to update
      await Future.delayed(const Duration(seconds: 2));
      
      if (isConnected) {
        _successfulConnectionAttempts++;
        _lastSuccessfulConnection = DateTime.now();
        _reconnectionAttempts = 0;
        _closeCircuit();
        
        logActivity('Database connection established successfully');
        
        // Notify other agents about successful connection
        await sendMessage(
          topic: 'database.connection.established',
          data: {
            'timestamp': DateTime.now().toIso8601String(),
            'connectionId': connectionStatus?.connectionId,
            'server': _config.server,
            'database': _config.database,
          },
          type: MessageType.event,
          priority: MessagePriority.high,
        );
      } else {
        throw Exception('Connection attempt did not result in connected state');
      }
    } catch (e, stackTrace) {
      _logger.e('Database connection attempt failed', error: e, stackTrace: stackTrace);
      _handleConnectionFailure(e);
    }
  }

  void _handleConnectionFailure(dynamic error) {
    _reconnectionAttempts++;
    
    if (_reconnectionAttempts >= _maxReconnectionAttempts) {
      _openCircuit();
      logActivity('Maximum reconnection attempts reached, opening circuit breaker', 
                 level: Level.error);
      
      // Notify other agents about persistent connection failure
      sendMessage(
        topic: 'database.connection.failed',
        data: {
          'timestamp': DateTime.now().toIso8601String(),
          'error': error.toString(),
          'attempts': _reconnectionAttempts,
          'circuitOpen': true,
        },
        type: MessageType.error,
        priority: MessagePriority.critical,
      ).catchError((e) => _logger.e('Failed to send connection failure message: $e'));
      
      return;
    }
    
    // Schedule reconnection with exponential backoff
    final delay = _calculateBackoffDelay(_reconnectionAttempts);
    logActivity('Scheduling reconnection attempt ${_reconnectionAttempts + 1} in ${delay.inSeconds}s');
    
    _reconnectionTimer?.cancel();
    _reconnectionTimer = Timer(delay, () async {
      if (currentState.isActive) {
        await _attemptConnection();
      }
    });
  }

  Duration _calculateBackoffDelay(int attemptNumber) {
    // Exponential backoff with jitter: base_delay * (2^attempt) + random_jitter
    final baseDelay = const Duration(seconds: 2);
    final exponentialDelay = Duration(
      milliseconds: (baseDelay.inMilliseconds * pow(2, attemptNumber)).toInt()
    );
    
    // Add random jitter (±25% of the delay)
    final jitter = Duration(
      milliseconds: (exponentialDelay.inMilliseconds * 0.25 * Random().nextDouble()).toInt()
    );
    
    // Cap at maximum delay of 5 minutes
    final totalDelay = exponentialDelay + jitter;
    return totalDelay > const Duration(minutes: 5) 
        ? const Duration(minutes: 5) 
        : totalDelay;
  }

  void _openCircuit() {
    _connectionCircuitOpen = true;
    _circuitOpenTime = DateTime.now();
    logActivity('Connection circuit breaker opened');
  }

  void _closeCircuit() {
    _connectionCircuitOpen = false;
    _circuitOpenTime = null;
    logActivity('Connection circuit breaker closed');
  }

  bool _shouldCloseCircuit() {
    if (!_connectionCircuitOpen || _circuitOpenTime == null) return false;
    return DateTime.now().difference(_circuitOpenTime!) > _circuitBreakerTimeout;
  }

  void _startPeriodicValidation() {
    // The health check system already provides periodic validation
    // Additional validation can be added here if needed
  }

  void _handleConnectionStatusChange(ConnectionStatus status) {
    logActivity('Connection status changed: ${status.state}', level: Level.debug);
    
    // Update agent metadata with connection info
    updateMetadata({
      'lastConnectionStatus': status.toMap(),
      'connectionState': status.state.name,
      'connectionHealth': status.health.name,
      'isUsable': status.isUsable,
      'responseTime': status.responseTime?.inMilliseconds,
      'lastStatusUpdate': DateTime.now().toIso8601String(),
    });
    
    // Broadcast status change to other agents
    sendMessage(
      topic: 'database.connection.status_changed',
      data: {
        'status': status.toMap(),
        'agentId': agentId,
        'timestamp': DateTime.now().toIso8601String(),
      },
      type: MessageType.event,
      priority: MessagePriority.normal,
    ).catchError((e) => _logger.e('Failed to broadcast status change: $e'));
  }

  void _recordResponseTime(Duration responseTime) {
    _recentResponseTimes.add(responseTime);
    
    if (_recentResponseTimes.length > _maxResponseTimeHistory) {
      _recentResponseTimes.removeAt(0);
    }
  }

  double _getAverageResponseTime() {
    if (_recentResponseTimes.isEmpty) return 0.0;
    
    final totalMs = _recentResponseTimes
        .fold<int>(0, (sum, time) => sum + time.inMilliseconds);
    return totalMs / _recentResponseTimes.length;
  }

  double _calculateHealthScore(Duration responseTime, ConnectionStatus status) {
    double score = 1.0;
    
    // Response time factor (0.4 weight)
    final responseMs = responseTime.inMilliseconds;
    double responseScore = 1.0;
    if (responseMs > 5000) responseScore = 0.0;
    else if (responseMs > 3000) responseScore = 0.2;
    else if (responseMs > 1000) responseScore = 0.5;
    else if (responseMs > 500) responseScore = 0.7;
    else if (responseMs > 100) responseScore = 0.9;
    
    // Connection health factor (0.4 weight)
    double connectionScore = status.healthScore;
    
    // Stability factor (0.2 weight)
    double stabilityScore = 1.0;
    if (_reconnectionAttempts > 0) {
      stabilityScore = max(0.0, 1.0 - (_reconnectionAttempts / _maxReconnectionAttempts));
    }
    
    score = (responseScore * 0.4) + (connectionScore * 0.4) + (stabilityScore * 0.2);
    return score.clamp(0.0, 1.0);
  }

  HealthStatus _getHealthStatus(double score) {
    if (score >= 0.8) return HealthStatus.healthy;
    if (score >= 0.6) return HealthStatus.degraded;
    if (score >= 0.3) return HealthStatus.unhealthy;
    return HealthStatus.critical;
  }

  List<String> _getConnectionRecommendations(ConnectionStatus status) {
    final recommendations = <String>[];
    
    if (status.retriesExhausted) {
      recommendations.add('Maximum retries exceeded, check configuration');
      recommendations.add('Verify SQL Server is running and accessible');
    }
    
    if (status.isConnectionError) {
      recommendations.add('Check network connectivity');
      recommendations.add('Verify server address and port');
      recommendations.add('Check firewall settings');
    }
    
    if (status.responseTime != null && status.responseTime!.inSeconds > 10) {
      recommendations.add('Query response time is slow, check server performance');
      recommendations.add('Consider optimizing queries or adding indexes');
    }
    
    if (status.warnings.isNotEmpty) {
      recommendations.add('Review connection warnings for issues');
    }
    
    if (recommendations.isEmpty) {
      recommendations.add('Monitor connection status and retry if needed');
    }
    
    return recommendations;
  }

  // Message handlers

  Future<Map<String, dynamic>> _handleQueryMessage(Map<String, dynamic> data) async {
    final sql = data['sql'] as String?;
    final parameters = _parseParameters(data['parameters']);
    final timeout = _parseDuration(data['timeout']);
    final useCache = data['useCache'] as bool? ?? false;
    final cacheDuration = _parseDuration(data['cacheDuration']);
    
    if (sql == null || sql.isEmpty) {
      return {'error': 'SQL query is required'};
    }
    
    final result = await databaseService.select(
      sql,
      parameters: parameters,
      timeout: timeout,
      useCache: useCache,
      cacheDuration: cacheDuration,
    );
    
    return result.toMap();
  }

  Future<Map<String, dynamic>> _handleExecuteMessage(Map<String, dynamic> data) async {
    final sql = data['sql'] as String?;
    final parameters = _parseParameters(data['parameters']);
    final timeout = _parseDuration(data['timeout']);
    
    if (sql == null || sql.isEmpty) {
      return {'error': 'SQL statement is required'};
    }
    
    final result = await databaseService.execute(
      sql,
      parameters: parameters,
      timeout: timeout,
    );
    
    return result.toMap();
  }

  Future<Map<String, dynamic>> _handleBatchMessage(Map<String, dynamic> data) async {
    final queries = data['queries'] as List<dynamic>?;
    final parameterSets = data['parameterSets'] as List<dynamic>?;
    final timeout = _parseDuration(data['timeout']);
    final stopOnFirstError = data['stopOnFirstError'] as bool? ?? true;
    
    if (queries == null || queries.isEmpty) {
      return {'error': 'Queries are required'};
    }
    
    final sqlQueries = queries.cast<String>();
    final parsedParameterSets = parameterSets?.map((params) => 
      _parseParameters(params)).toList();
    
    final result = await databaseService.executeBatch(
      sqlQueries,
      parameterSets: parsedParameterSets,
      timeout: timeout,
      stopOnFirstError: stopOnFirstError,
    );
    
    return result.toMap();
  }

  Future<Map<String, dynamic>> _handleStoredProcedureMessage(Map<String, dynamic> data) async {
    final procedureName = data['procedureName'] as String?;
    final parameters = _parseParameters(data['parameters']);
    final timeout = _parseDuration(data['timeout']);
    
    if (procedureName == null || procedureName.isEmpty) {
      return {'error': 'Stored procedure name is required'};
    }
    
    final result = await databaseService.executeStoredProcedure(
      procedureName,
      parameters: parameters,
      timeout: timeout,
    );
    
    return result.toMap();
  }

  Future<Map<String, dynamic>> _handleBeginTransactionMessage(Map<String, dynamic> data) async {
    final isolationLevel = data['isolationLevel'] as String? ?? 'READ_COMMITTED';
    final transactionName = data['transactionName'] as String?;
    final timeout = _parseDuration(data['timeout']);
    
    try {
      final transaction = await databaseService.beginTransaction(
        isolationLevel: isolationLevel,
        transactionName: transactionName,
        timeout: timeout,
      );
      
      return {
        'success': true,
        'transactionId': transaction.id,
        'isolationLevel': transaction.isolationLevel,
        'transactionName': transaction.name,
        'startTime': transaction.startTime.toIso8601String(),
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> _handleCommitTransactionMessage(Map<String, dynamic> data) async {
    final transactionId = data['transactionId'] as String?;
    
    if (transactionId == null) {
      return {'error': 'Transaction ID is required'};
    }
    
    try {
      // The database service will handle finding and committing the transaction
      // We'll pass the transaction ID and let the service handle the lookup
      await sendMessage(
        topic: 'database.internal.commit_transaction',
        data: {'transactionId': transactionId},
        type: MessageType.command,
      );
      
      return {
        'success': true,
        'transactionId': transactionId,
        'message': 'Transaction commit request sent',
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> _handleRollbackTransactionMessage(Map<String, dynamic> data) async {
    final transactionId = data['transactionId'] as String?;
    final savepointName = data['savepointName'] as String?;
    
    if (transactionId == null) {
      return {'error': 'Transaction ID is required'};
    }
    
    try {
      // The database service will handle finding and rolling back the transaction
      await sendMessage(
        topic: 'database.internal.rollback_transaction',
        data: {
          'transactionId': transactionId,
          'savepointName': savepointName,
        },
        type: MessageType.command,
      );
      
      return {
        'success': true,
        'transactionId': transactionId,
        'savepointName': savepointName,
        'message': 'Transaction rollback request sent',
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> _handleConnectionTestMessage(Map<String, dynamic> data) async {
    try {
      await _attemptConnection();
      return {
        'success': isConnected,
        'status': connectionStatus?.toMap(),
        'timestamp': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      };
    }
  }

  Future<Map<String, dynamic>> _handleConnectionStatusMessage(Map<String, dynamic> data) async {
    return {
      'status': connectionStatus?.toMap(),
      'isConnected': isConnected,
      'isOnline': isOnline,
      'statistics': databaseService.getStatistics(),
      'agentState': currentState.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  Future<Map<String, dynamic>> _handleStatisticsMessage(Map<String, dynamic> data) async {
    final stats = databaseService.getStatistics();
    stats.addAll({
      'reconnectionAttempts': _reconnectionAttempts,
      'totalConnectionAttempts': _totalConnectionAttempts,
      'successfulConnectionAttempts': _successfulConnectionAttempts,
      'connectionSuccessRate': _totalConnectionAttempts > 0 
          ? (_successfulConnectionAttempts / _totalConnectionAttempts) * 100 
          : 0.0,
      'averageResponseTime': _getAverageResponseTime(),
      'lastSuccessfulConnection': _lastSuccessfulConnection?.toIso8601String(),
      'circuitBreakerOpen': _connectionCircuitOpen,
      'circuitOpenTime': _circuitOpenTime?.toIso8601String(),
    });
    
    return stats;
  }

  Future<Map<String, dynamic>> _handleClearCacheMessage(Map<String, dynamic> data) async {
    try {
      await databaseService.clearCaches();
      return {
        'success': true,
        'message': 'Caches cleared successfully',
        'timestamp': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      };
    }
  }

  Future<Map<String, dynamic>> _handleNetworkChangedMessage(Map<String, dynamic> data) async {
    final isOnline = data['isOnline'] as bool? ?? true;
    
    logActivity('Network status changed: ${isOnline ? 'online' : 'offline'}');
    
    if (isOnline && !this.isOnline) {
      // Network came back online, attempt reconnection
      logActivity('Network restored, attempting reconnection');
      await _attemptConnection();
    }
    
    return {
      'acknowledged': true,
      'currentStatus': isConnected,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  Future<Map<String, dynamic>> _handleConfigUpdateMessage(Map<String, dynamic> data) async {
    logActivity('Configuration update requested', level: Level.warning);
    
    // For security, configuration updates require agent restart
    return {
      'acknowledged': true,
      'message': 'Configuration updates require agent restart',
      'requiresRestart': true,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  // Helper methods

  List<SqlParameter> _parseParameters(dynamic parameters) {
    if (parameters == null) return [];
    
    if (parameters is List<dynamic>) {
      return parameters.map((param) {
        if (param is Map<String, dynamic>) {
          return SqlParameter(
            name: param['name'] ?? '',
            value: param['value'],
            sqlType: param['sqlType'] ?? 'NVARCHAR',
            size: param['size'],
            isOutput: param['isOutput'] ?? false,
          );
        }
        return SqlParameter(name: '', value: param);
      }).toList();
    }
    
    return [];
  }

  Duration? _parseDuration(dynamic duration) {
    if (duration == null) return null;
    
    if (duration is int) {
      return Duration(milliseconds: duration);
    }
    
    if (duration is String) {
      final ms = int.tryParse(duration);
      return ms != null ? Duration(milliseconds: ms) : null;
    }
    
    return null;
  }
}

