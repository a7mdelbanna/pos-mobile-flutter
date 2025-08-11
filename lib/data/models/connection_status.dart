import 'package:equatable/equatable.dart';

/// Represents the status of a database connection
enum ConnectionState {
  /// Connection is not established
  disconnected,
  
  /// Currently attempting to connect
  connecting,
  
  /// Connection is established and healthy
  connected,
  
  /// Connection is established but experiencing issues
  degraded,
  
  /// Connection is in an error state
  error,
  
  /// Connection is being closed
  disconnecting,
  
  /// Connection has been disposed
  disposed,
}

/// Connection health status
enum ConnectionHealth {
  /// Connection is performing optimally
  excellent,
  
  /// Connection is performing well
  good,
  
  /// Connection is performing adequately
  fair,
  
  /// Connection is performing poorly
  poor,
  
  /// Connection is not functional
  critical,
}

/// Detailed connection status information
class ConnectionStatus extends Equatable {
  const ConnectionStatus({
    required this.connectionId,
    required this.state,
    required this.health,
    this.server,
    this.database,
    this.username,
    this.connectedAt,
    this.lastActivity,
    this.lastHealthCheck,
    this.responseTime,
    this.errorMessage,
    this.errorCode,
    this.retryCount = 0,
    this.maxRetries = 3,
    this.isPooledConnection = false,
    this.pooledConnectionCount = 0,
    this.activeConnectionCount = 0,
    this.networkLatency,
    this.sqlServerVersion,
    this.connectionProtocol,
    this.encryptionEnabled = false,
    this.compressionEnabled = false,
    this.multipleActiveResultSets = false,
    this.transactionIsolationLevel,
    this.currentDatabase,
    this.applicationName,
    this.workstationId,
    this.processId,
    this.sessionId,
    this.metadata = const {},
    this.warnings = const [],
    this.statistics,
  });

  /// Unique identifier for this connection
  final String connectionId;

  /// Current state of the connection
  final ConnectionState state;

  /// Health status of the connection
  final ConnectionHealth health;

  /// Server information
  final String? server;
  final String? database;
  final String? username;

  /// Timing information
  final DateTime? connectedAt;
  final DateTime? lastActivity;
  final DateTime? lastHealthCheck;
  final Duration? responseTime;
  final Duration? networkLatency;

  /// Error information
  final String? errorMessage;
  final int? errorCode;
  final int retryCount;
  final int maxRetries;

  /// Connection pool information
  final bool isPooledConnection;
  final int pooledConnectionCount;
  final int activeConnectionCount;

  /// Server and protocol information
  final String? sqlServerVersion;
  final String? connectionProtocol;
  final bool encryptionEnabled;
  final bool compressionEnabled;
  final bool multipleActiveResultSets;

  /// Session information
  final String? transactionIsolationLevel;
  final String? currentDatabase;
  final String? applicationName;
  final String? workstationId;
  final int? processId;
  final int? sessionId;

  /// Additional metadata
  final Map<String, dynamic> metadata;
  final List<String> warnings;

  /// Connection statistics
  final ConnectionStatistics? statistics;

  /// Whether the connection is usable
  bool get isUsable => state == ConnectionState.connected || 
                       state == ConnectionState.degraded;

  /// Whether the connection is healthy
  bool get isHealthy => health == ConnectionHealth.excellent || 
                        health == ConnectionHealth.good;

  /// Whether the connection needs attention
  bool get needsAttention => health == ConnectionHealth.poor || 
                             health == ConnectionHealth.critical ||
                             warnings.isNotEmpty;

  /// Whether retry attempts are exhausted
  bool get retriesExhausted => retryCount >= maxRetries;

  /// Connection uptime
  Duration? get uptime => connectedAt != null 
      ? DateTime.now().difference(connectedAt!) 
      : null;

  /// Time since last activity
  Duration? get idleTime => lastActivity != null 
      ? DateTime.now().difference(lastActivity!) 
      : null;

  /// Gets connection health score (0.0 to 1.0)
  double get healthScore {
    switch (health) {
      case ConnectionHealth.excellent:
        return 1.0;
      case ConnectionHealth.good:
        return 0.8;
      case ConnectionHealth.fair:
        return 0.6;
      case ConnectionHealth.poor:
        return 0.4;
      case ConnectionHealth.critical:
        return 0.0;
    }
  }

  /// Creates a new connection status for initial connection
  factory ConnectionStatus.connecting({
    required String connectionId,
    String? server,
    String? database,
    String? username,
    Map<String, dynamic> metadata = const {},
  }) {
    return ConnectionStatus(
      connectionId: connectionId,
      state: ConnectionState.connecting,
      health: ConnectionHealth.fair,
      server: server,
      database: database,
      username: username,
      metadata: metadata,
    );
  }

  /// Creates a successful connection status
  factory ConnectionStatus.connected({
    required String connectionId,
    required String server,
    required String database,
    required String username,
    Duration? responseTime,
    String? sqlServerVersion,
    String? connectionProtocol,
    bool encryptionEnabled = false,
    bool compressionEnabled = false,
    bool multipleActiveResultSets = false,
    String? applicationName,
    String? workstationId,
    int? processId,
    int? sessionId,
    bool isPooledConnection = false,
    int pooledConnectionCount = 0,
    int activeConnectionCount = 0,
    Map<String, dynamic> metadata = const {},
  }) {
    final now = DateTime.now();
    return ConnectionStatus(
      connectionId: connectionId,
      state: ConnectionState.connected,
      health: ConnectionHealth.excellent,
      server: server,
      database: database,
      username: username,
      connectedAt: now,
      lastActivity: now,
      lastHealthCheck: now,
      responseTime: responseTime,
      sqlServerVersion: sqlServerVersion,
      connectionProtocol: connectionProtocol,
      encryptionEnabled: encryptionEnabled,
      compressionEnabled: compressionEnabled,
      multipleActiveResultSets: multipleActiveResultSets,
      applicationName: applicationName,
      workstationId: workstationId,
      processId: processId,
      sessionId: sessionId,
      isPooledConnection: isPooledConnection,
      pooledConnectionCount: pooledConnectionCount,
      activeConnectionCount: activeConnectionCount,
      metadata: metadata,
    );
  }

  /// Creates a failed connection status
  factory ConnectionStatus.failed({
    required String connectionId,
    required String errorMessage,
    int? errorCode,
    int retryCount = 0,
    int maxRetries = 3,
    String? server,
    String? database,
    String? username,
    Map<String, dynamic> metadata = const {},
  }) {
    return ConnectionStatus(
      connectionId: connectionId,
      state: ConnectionState.error,
      health: ConnectionHealth.critical,
      server: server,
      database: database,
      username: username,
      errorMessage: errorMessage,
      errorCode: errorCode,
      retryCount: retryCount,
      maxRetries: maxRetries,
      lastHealthCheck: DateTime.now(),
      metadata: metadata,
    );
  }

  /// Creates a degraded connection status
  factory ConnectionStatus.degraded({
    required String connectionId,
    required String reason,
    Duration? responseTime,
    Duration? networkLatency,
    List<String> warnings = const [],
    ConnectionStatus? previousStatus,
    Map<String, dynamic> metadata = const {},
  }) {
    return (previousStatus ?? 
            ConnectionStatus(
              connectionId: connectionId, 
              state: ConnectionState.connected,
              health: ConnectionHealth.fair,
            )
           ).copyWith(
      state: ConnectionState.degraded,
      health: ConnectionHealth.fair,
      responseTime: responseTime,
      networkLatency: networkLatency,
      warnings: warnings.isEmpty ? [reason] : warnings,
      lastHealthCheck: DateTime.now(),
      metadata: {...previousStatus?.metadata ?? {}, ...metadata},
    );
  }

  /// Updates the connection status with new health check results
  ConnectionStatus withHealthCheck({
    required Duration responseTime,
    Duration? networkLatency,
    ConnectionHealth? health,
    List<String>? warnings,
    Map<String, dynamic>? additionalMetadata,
  }) {
    // Determine health based on response time if not provided
    ConnectionHealth newHealth = health ?? _calculateHealthFromResponseTime(responseTime);

    return copyWith(
      health: newHealth,
      responseTime: responseTime,
      networkLatency: networkLatency,
      lastHealthCheck: DateTime.now(),
      lastActivity: DateTime.now(),
      warnings: warnings,
      metadata: additionalMetadata != null 
          ? {...metadata, ...additionalMetadata}
          : metadata,
    );
  }

  /// Updates activity timestamp
  ConnectionStatus withActivity() {
    return copyWith(lastActivity: DateTime.now());
  }

  /// Increments retry count
  ConnectionStatus withRetry() {
    return copyWith(retryCount: retryCount + 1);
  }

  /// Resets retry count
  ConnectionStatus withResetRetries() {
    return copyWith(retryCount: 0);
  }

  ConnectionHealth _calculateHealthFromResponseTime(Duration responseTime) {
    final ms = responseTime.inMilliseconds;
    if (ms <= 100) return ConnectionHealth.excellent;
    if (ms <= 500) return ConnectionHealth.good;
    if (ms <= 1000) return ConnectionHealth.fair;
    if (ms <= 3000) return ConnectionHealth.poor;
    return ConnectionHealth.critical;
  }

  /// Converts the status to a Map for serialization
  Map<String, dynamic> toMap() {
    return {
      'connectionId': connectionId,
      'state': state.name,
      'health': health.name,
      'server': server,
      'database': database,
      'username': username,
      'connectedAt': connectedAt?.toIso8601String(),
      'lastActivity': lastActivity?.toIso8601String(),
      'lastHealthCheck': lastHealthCheck?.toIso8601String(),
      'responseTimeMs': responseTime?.inMilliseconds,
      'networkLatencyMs': networkLatency?.inMilliseconds,
      'errorMessage': errorMessage,
      'errorCode': errorCode,
      'retryCount': retryCount,
      'maxRetries': maxRetries,
      'isPooledConnection': isPooledConnection,
      'pooledConnectionCount': pooledConnectionCount,
      'activeConnectionCount': activeConnectionCount,
      'sqlServerVersion': sqlServerVersion,
      'connectionProtocol': connectionProtocol,
      'encryptionEnabled': encryptionEnabled,
      'compressionEnabled': compressionEnabled,
      'multipleActiveResultSets': multipleActiveResultSets,
      'transactionIsolationLevel': transactionIsolationLevel,
      'currentDatabase': currentDatabase,
      'applicationName': applicationName,
      'workstationId': workstationId,
      'processId': processId,
      'sessionId': sessionId,
      'metadata': metadata,
      'warnings': warnings,
      'statistics': statistics?.toMap(),
      'healthScore': healthScore,
      'isUsable': isUsable,
      'isHealthy': isHealthy,
      'needsAttention': needsAttention,
      'retriesExhausted': retriesExhausted,
      'uptimeSeconds': uptime?.inSeconds,
      'idleTimeSeconds': idleTime?.inSeconds,
    };
  }

  /// Creates a ConnectionStatus from a Map
  factory ConnectionStatus.fromMap(Map<String, dynamic> map) {
    return ConnectionStatus(
      connectionId: map['connectionId'],
      state: ConnectionState.values.firstWhere(
        (e) => e.name == map['state'],
        orElse: () => ConnectionState.disconnected,
      ),
      health: ConnectionHealth.values.firstWhere(
        (e) => e.name == map['health'],
        orElse: () => ConnectionHealth.critical,
      ),
      server: map['server'],
      database: map['database'],
      username: map['username'],
      connectedAt: map['connectedAt'] != null 
          ? DateTime.parse(map['connectedAt']) 
          : null,
      lastActivity: map['lastActivity'] != null 
          ? DateTime.parse(map['lastActivity']) 
          : null,
      lastHealthCheck: map['lastHealthCheck'] != null 
          ? DateTime.parse(map['lastHealthCheck']) 
          : null,
      responseTime: map['responseTimeMs'] != null 
          ? Duration(milliseconds: map['responseTimeMs']) 
          : null,
      networkLatency: map['networkLatencyMs'] != null 
          ? Duration(milliseconds: map['networkLatencyMs']) 
          : null,
      errorMessage: map['errorMessage'],
      errorCode: map['errorCode'],
      retryCount: map['retryCount'] ?? 0,
      maxRetries: map['maxRetries'] ?? 3,
      isPooledConnection: map['isPooledConnection'] ?? false,
      pooledConnectionCount: map['pooledConnectionCount'] ?? 0,
      activeConnectionCount: map['activeConnectionCount'] ?? 0,
      sqlServerVersion: map['sqlServerVersion'],
      connectionProtocol: map['connectionProtocol'],
      encryptionEnabled: map['encryptionEnabled'] ?? false,
      compressionEnabled: map['compressionEnabled'] ?? false,
      multipleActiveResultSets: map['multipleActiveResultSets'] ?? false,
      transactionIsolationLevel: map['transactionIsolationLevel'],
      currentDatabase: map['currentDatabase'],
      applicationName: map['applicationName'],
      workstationId: map['workstationId'],
      processId: map['processId'],
      sessionId: map['sessionId'],
      metadata: map['metadata']?.cast<String, dynamic>() ?? {},
      warnings: (map['warnings'] as List<dynamic>?)?.cast<String>() ?? [],
      statistics: map['statistics'] != null 
          ? ConnectionStatistics.fromMap(map['statistics']) 
          : null,
    );
  }

  /// Creates a copy with updated values
  ConnectionStatus copyWith({
    String? connectionId,
    ConnectionState? state,
    ConnectionHealth? health,
    String? server,
    String? database,
    String? username,
    DateTime? connectedAt,
    DateTime? lastActivity,
    DateTime? lastHealthCheck,
    Duration? responseTime,
    Duration? networkLatency,
    String? errorMessage,
    int? errorCode,
    int? retryCount,
    int? maxRetries,
    bool? isPooledConnection,
    int? pooledConnectionCount,
    int? activeConnectionCount,
    String? sqlServerVersion,
    String? connectionProtocol,
    bool? encryptionEnabled,
    bool? compressionEnabled,
    bool? multipleActiveResultSets,
    String? transactionIsolationLevel,
    String? currentDatabase,
    String? applicationName,
    String? workstationId,
    int? processId,
    int? sessionId,
    Map<String, dynamic>? metadata,
    List<String>? warnings,
    ConnectionStatistics? statistics,
  }) {
    return ConnectionStatus(
      connectionId: connectionId ?? this.connectionId,
      state: state ?? this.state,
      health: health ?? this.health,
      server: server ?? this.server,
      database: database ?? this.database,
      username: username ?? this.username,
      connectedAt: connectedAt ?? this.connectedAt,
      lastActivity: lastActivity ?? this.lastActivity,
      lastHealthCheck: lastHealthCheck ?? this.lastHealthCheck,
      responseTime: responseTime ?? this.responseTime,
      networkLatency: networkLatency ?? this.networkLatency,
      errorMessage: errorMessage ?? this.errorMessage,
      errorCode: errorCode ?? this.errorCode,
      retryCount: retryCount ?? this.retryCount,
      maxRetries: maxRetries ?? this.maxRetries,
      isPooledConnection: isPooledConnection ?? this.isPooledConnection,
      pooledConnectionCount: pooledConnectionCount ?? this.pooledConnectionCount,
      activeConnectionCount: activeConnectionCount ?? this.activeConnectionCount,
      sqlServerVersion: sqlServerVersion ?? this.sqlServerVersion,
      connectionProtocol: connectionProtocol ?? this.connectionProtocol,
      encryptionEnabled: encryptionEnabled ?? this.encryptionEnabled,
      compressionEnabled: compressionEnabled ?? this.compressionEnabled,
      multipleActiveResultSets: multipleActiveResultSets ?? this.multipleActiveResultSets,
      transactionIsolationLevel: transactionIsolationLevel ?? this.transactionIsolationLevel,
      currentDatabase: currentDatabase ?? this.currentDatabase,
      applicationName: applicationName ?? this.applicationName,
      workstationId: workstationId ?? this.workstationId,
      processId: processId ?? this.processId,
      sessionId: sessionId ?? this.sessionId,
      metadata: metadata ?? this.metadata,
      warnings: warnings ?? this.warnings,
      statistics: statistics ?? this.statistics,
    );
  }

  @override
  List<Object?> get props => [
    connectionId,
    state,
    health,
    server,
    database,
    username,
    connectedAt,
    lastActivity,
    lastHealthCheck,
    responseTime,
    networkLatency,
    errorMessage,
    errorCode,
    retryCount,
    maxRetries,
    isPooledConnection,
    pooledConnectionCount,
    activeConnectionCount,
    sqlServerVersion,
    connectionProtocol,
    encryptionEnabled,
    compressionEnabled,
    multipleActiveResultSets,
    transactionIsolationLevel,
    currentDatabase,
    applicationName,
    workstationId,
    processId,
    sessionId,
    metadata,
    warnings,
    statistics,
  ];

  @override
  String toString() {
    return 'ConnectionStatus(id: $connectionId, state: $state, health: $health, '
           'server: $server, database: $database, responseTime: ${responseTime?.inMilliseconds}ms)';
  }
}

/// Connection statistics for monitoring and analysis
class ConnectionStatistics extends Equatable {
  const ConnectionStatistics({
    this.totalQueries = 0,
    this.successfulQueries = 0,
    this.failedQueries = 0,
    this.totalResponseTime = Duration.zero,
    this.averageResponseTime = Duration.zero,
    this.minResponseTime,
    this.maxResponseTime,
    this.bytesReceived = 0,
    this.bytesSent = 0,
    this.connectionsCreated = 0,
    this.connectionsDestroyed = 0,
    this.transactionsStarted = 0,
    this.transactionsCommitted = 0,
    this.transactionsRolledBack = 0,
    this.deadlocksDetected = 0,
    this.timeoutsEncountered = 0,
    this.lastResetTime,
  });

  final int totalQueries;
  final int successfulQueries;
  final int failedQueries;
  final Duration totalResponseTime;
  final Duration averageResponseTime;
  final Duration? minResponseTime;
  final Duration? maxResponseTime;
  final int bytesReceived;
  final int bytesSent;
  final int connectionsCreated;
  final int connectionsDestroyed;
  final int transactionsStarted;
  final int transactionsCommitted;
  final int transactionsRolledBack;
  final int deadlocksDetected;
  final int timeoutsEncountered;
  final DateTime? lastResetTime;

  /// Success rate as a percentage
  double get successRate => totalQueries > 0 
      ? (successfulQueries / totalQueries) * 100 
      : 0.0;

  /// Failure rate as a percentage
  double get failureRate => totalQueries > 0 
      ? (failedQueries / totalQueries) * 100 
      : 0.0;

  /// Total data transferred in bytes
  int get totalBytesTransferred => bytesReceived + bytesSent;

  /// Transaction success rate
  double get transactionSuccessRate => transactionsStarted > 0 
      ? (transactionsCommitted / transactionsStarted) * 100 
      : 0.0;

  /// Creates updated statistics with a new query result
  ConnectionStatistics withQuery({
    required bool success,
    required Duration responseTime,
    int bytesReceived = 0,
    int bytesSent = 0,
  }) {
    final newTotalQueries = totalQueries + 1;
    final newSuccessfulQueries = success ? successfulQueries + 1 : successfulQueries;
    final newFailedQueries = success ? failedQueries : failedQueries + 1;
    final newTotalResponseTime = totalResponseTime + responseTime;
    final newAverageResponseTime = Duration(
      milliseconds: newTotalResponseTime.inMilliseconds ~/ newTotalQueries
    );
    final newMinResponseTime = minResponseTime == null || responseTime < minResponseTime!
        ? responseTime : minResponseTime;
    final newMaxResponseTime = maxResponseTime == null || responseTime > maxResponseTime!
        ? responseTime : maxResponseTime;

    return copyWith(
      totalQueries: newTotalQueries,
      successfulQueries: newSuccessfulQueries,
      failedQueries: newFailedQueries,
      totalResponseTime: newTotalResponseTime,
      averageResponseTime: newAverageResponseTime,
      minResponseTime: newMinResponseTime,
      maxResponseTime: newMaxResponseTime,
      bytesReceived: this.bytesReceived + bytesReceived,
      bytesSent: this.bytesSent + bytesSent,
    );
  }

  /// Creates updated statistics with connection creation
  ConnectionStatistics withConnectionCreated() {
    return copyWith(connectionsCreated: connectionsCreated + 1);
  }

  /// Creates updated statistics with connection destruction
  ConnectionStatistics withConnectionDestroyed() {
    return copyWith(connectionsDestroyed: connectionsDestroyed + 1);
  }

  /// Creates updated statistics with transaction event
  ConnectionStatistics withTransaction({
    bool started = false,
    bool committed = false,
    bool rolledBack = false,
  }) {
    return copyWith(
      transactionsStarted: started ? transactionsStarted + 1 : transactionsStarted,
      transactionsCommitted: committed ? transactionsCommitted + 1 : transactionsCommitted,
      transactionsRolledBack: rolledBack ? transactionsRolledBack + 1 : transactionsRolledBack,
    );
  }

  /// Creates updated statistics with deadlock detection
  ConnectionStatistics withDeadlock() {
    return copyWith(deadlocksDetected: deadlocksDetected + 1);
  }

  /// Creates updated statistics with timeout
  ConnectionStatistics withTimeout() {
    return copyWith(timeoutsEncountered: timeoutsEncountered + 1);
  }

  /// Resets all statistics
  ConnectionStatistics reset() {
    return const ConnectionStatistics(lastResetTime: null)
        .copyWith(lastResetTime: DateTime.now());
  }

  /// Converts to Map for serialization
  Map<String, dynamic> toMap() {
    return {
      'totalQueries': totalQueries,
      'successfulQueries': successfulQueries,
      'failedQueries': failedQueries,
      'totalResponseTimeMs': totalResponseTime.inMilliseconds,
      'averageResponseTimeMs': averageResponseTime.inMilliseconds,
      'minResponseTimeMs': minResponseTime?.inMilliseconds,
      'maxResponseTimeMs': maxResponseTime?.inMilliseconds,
      'bytesReceived': bytesReceived,
      'bytesSent': bytesSent,
      'totalBytesTransferred': totalBytesTransferred,
      'connectionsCreated': connectionsCreated,
      'connectionsDestroyed': connectionsDestroyed,
      'transactionsStarted': transactionsStarted,
      'transactionsCommitted': transactionsCommitted,
      'transactionsRolledBack': transactionsRolledBack,
      'deadlocksDetected': deadlocksDetected,
      'timeoutsEncountered': timeoutsEncountered,
      'successRate': successRate,
      'failureRate': failureRate,
      'transactionSuccessRate': transactionSuccessRate,
      'lastResetTime': lastResetTime?.toIso8601String(),
    };
  }

  /// Creates from Map
  factory ConnectionStatistics.fromMap(Map<String, dynamic> map) {
    return ConnectionStatistics(
      totalQueries: map['totalQueries'] ?? 0,
      successfulQueries: map['successfulQueries'] ?? 0,
      failedQueries: map['failedQueries'] ?? 0,
      totalResponseTime: Duration(milliseconds: map['totalResponseTimeMs'] ?? 0),
      averageResponseTime: Duration(milliseconds: map['averageResponseTimeMs'] ?? 0),
      minResponseTime: map['minResponseTimeMs'] != null 
          ? Duration(milliseconds: map['minResponseTimeMs']) 
          : null,
      maxResponseTime: map['maxResponseTimeMs'] != null 
          ? Duration(milliseconds: map['maxResponseTimeMs']) 
          : null,
      bytesReceived: map['bytesReceived'] ?? 0,
      bytesSent: map['bytesSent'] ?? 0,
      connectionsCreated: map['connectionsCreated'] ?? 0,
      connectionsDestroyed: map['connectionsDestroyed'] ?? 0,
      transactionsStarted: map['transactionsStarted'] ?? 0,
      transactionsCommitted: map['transactionsCommitted'] ?? 0,
      transactionsRolledBack: map['transactionsRolledBack'] ?? 0,
      deadlocksDetected: map['deadlocksDetected'] ?? 0,
      timeoutsEncountered: map['timeoutsEncountered'] ?? 0,
      lastResetTime: map['lastResetTime'] != null 
          ? DateTime.parse(map['lastResetTime']) 
          : null,
    );
  }

  /// Creates a copy with updated values
  ConnectionStatistics copyWith({
    int? totalQueries,
    int? successfulQueries,
    int? failedQueries,
    Duration? totalResponseTime,
    Duration? averageResponseTime,
    Duration? minResponseTime,
    Duration? maxResponseTime,
    int? bytesReceived,
    int? bytesSent,
    int? connectionsCreated,
    int? connectionsDestroyed,
    int? transactionsStarted,
    int? transactionsCommitted,
    int? transactionsRolledBack,
    int? deadlocksDetected,
    int? timeoutsEncountered,
    DateTime? lastResetTime,
  }) {
    return ConnectionStatistics(
      totalQueries: totalQueries ?? this.totalQueries,
      successfulQueries: successfulQueries ?? this.successfulQueries,
      failedQueries: failedQueries ?? this.failedQueries,
      totalResponseTime: totalResponseTime ?? this.totalResponseTime,
      averageResponseTime: averageResponseTime ?? this.averageResponseTime,
      minResponseTime: minResponseTime ?? this.minResponseTime,
      maxResponseTime: maxResponseTime ?? this.maxResponseTime,
      bytesReceived: bytesReceived ?? this.bytesReceived,
      bytesSent: bytesSent ?? this.bytesSent,
      connectionsCreated: connectionsCreated ?? this.connectionsCreated,
      connectionsDestroyed: connectionsDestroyed ?? this.connectionsDestroyed,
      transactionsStarted: transactionsStarted ?? this.transactionsStarted,
      transactionsCommitted: transactionsCommitted ?? this.transactionsCommitted,
      transactionsRolledBack: transactionsRolledBack ?? this.transactionsRolledBack,
      deadlocksDetected: deadlocksDetected ?? this.deadlocksDetected,
      timeoutsEncountered: timeoutsEncountered ?? this.timeoutsEncountered,
      lastResetTime: lastResetTime ?? this.lastResetTime,
    );
  }

  @override
  List<Object?> get props => [
    totalQueries,
    successfulQueries,
    failedQueries,
    totalResponseTime,
    averageResponseTime,
    minResponseTime,
    maxResponseTime,
    bytesReceived,
    bytesSent,
    connectionsCreated,
    connectionsDestroyed,
    transactionsStarted,
    transactionsCommitted,
    transactionsRolledBack,
    deadlocksDetected,
    timeoutsEncountered,
    lastResetTime,
  ];

  @override
  String toString() {
    return 'ConnectionStatistics(queries: $totalQueries, success: ${successRate.toStringAsFixed(1)}%, '
           'avgResponseTime: ${averageResponseTime.inMilliseconds}ms)';
  }
}