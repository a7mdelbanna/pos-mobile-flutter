import 'package:equatable/equatable.dart';

/// Enumeration of all possible agent states
enum AgentStatus {
  /// Agent has been created but not initialized
  uninitialized,
  
  /// Agent is currently initializing
  initializing,
  
  /// Agent is ready to accept work
  ready,
  
  /// Agent is currently processing work
  busy,
  
  /// Agent has encountered an error
  error,
  
  /// Agent has been disposed and cannot be used
  disposed,
}

/// Priority levels for agents
enum AgentPriority {
  /// Critical infrastructure components (Database, Auth)
  critical(4),
  
  /// Essential features (UI/UX, Core Data)
  high(3),
  
  /// Feature-specific components (Business Logic)
  medium(2),
  
  /// Nice-to-have components (Logging, Analytics)
  low(1);

  const AgentPriority(this.value);
  final int value;
}

/// Error classification for agents
enum AgentErrorType {
  /// Error that can be recovered automatically
  recoverable,
  
  /// Error that requires manual intervention
  nonRecoverable,
  
  /// Error that allows degraded functionality
  degraded,
  
  /// Critical error that affects core functionality
  critical,
}

/// Agent state container with immutable state transitions
class AgentState extends Equatable {
  const AgentState({
    required this.agentId,
    required this.status,
    required this.priority,
    this.lastStatusChange,
    this.errorMessage,
    this.errorType,
    this.healthScore = 1.0,
    this.retryCount = 0,
    this.dependencies = const [],
    this.metadata = const {},
  });

  final String agentId;
  final AgentStatus status;
  final AgentPriority priority;
  final DateTime? lastStatusChange;
  final String? errorMessage;
  final AgentErrorType? errorType;
  final double healthScore; // 0.0 to 1.0
  final int retryCount;
  final List<String> dependencies;
  final Map<String, dynamic> metadata;

  /// Creates a new state with updated values
  AgentState copyWith({
    String? agentId,
    AgentStatus? status,
    AgentPriority? priority,
    DateTime? lastStatusChange,
    String? errorMessage,
    AgentErrorType? errorType,
    double? healthScore,
    int? retryCount,
    List<String>? dependencies,
    Map<String, dynamic>? metadata,
  }) {
    return AgentState(
      agentId: agentId ?? this.agentId,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      lastStatusChange: lastStatusChange ?? this.lastStatusChange,
      errorMessage: errorMessage ?? this.errorMessage,
      errorType: errorType ?? this.errorType,
      healthScore: healthScore ?? this.healthScore,
      retryCount: retryCount ?? this.retryCount,
      dependencies: dependencies ?? this.dependencies,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Validates if state transition is allowed
  bool canTransitionTo(AgentStatus newStatus) {
    switch (status) {
      case AgentStatus.uninitialized:
        return newStatus == AgentStatus.initializing || newStatus == AgentStatus.disposed;
      case AgentStatus.initializing:
        return newStatus == AgentStatus.ready || 
               newStatus == AgentStatus.error || 
               newStatus == AgentStatus.disposed;
      case AgentStatus.ready:
        return newStatus == AgentStatus.busy || 
               newStatus == AgentStatus.error || 
               newStatus == AgentStatus.disposed;
      case AgentStatus.busy:
        return newStatus == AgentStatus.ready || 
               newStatus == AgentStatus.error || 
               newStatus == AgentStatus.disposed;
      case AgentStatus.error:
        return newStatus == AgentStatus.initializing || 
               newStatus == AgentStatus.ready || 
               newStatus == AgentStatus.disposed;
      case AgentStatus.disposed:
        return false; // Cannot transition from disposed
    }
  }

  /// Creates a transition to a new status
  AgentState transitionTo(AgentStatus newStatus, {
    String? errorMessage,
    AgentErrorType? errorType,
    double? healthScore,
  }) {
    if (!canTransitionTo(newStatus)) {
      throw StateError(
        'Cannot transition from $status to $newStatus for agent $agentId'
      );
    }

    return copyWith(
      status: newStatus,
      lastStatusChange: DateTime.now(),
      errorMessage: newStatus == AgentStatus.error ? errorMessage : null,
      errorType: newStatus == AgentStatus.error ? errorType : null,
      healthScore: healthScore,
      retryCount: newStatus == AgentStatus.error ? retryCount + 1 : 0,
    );
  }

  /// Checks if agent is in a working state
  bool get isActive => status == AgentStatus.ready || status == AgentStatus.busy;

  /// Checks if agent is healthy
  bool get isHealthy => healthScore > 0.5 && status != AgentStatus.error;

  /// Checks if agent needs recovery
  bool get needsRecovery => status == AgentStatus.error && 
                           (errorType == AgentErrorType.recoverable || 
                            errorType == AgentErrorType.degraded);

  /// Checks if agent is critical for system operation
  bool get isCritical => priority == AgentPriority.critical;

  @override
  List<Object?> get props => [
    agentId,
    status,
    priority,
    lastStatusChange,
    errorMessage,
    errorType,
    healthScore,
    retryCount,
    dependencies,
    metadata,
  ];

  @override
  String toString() {
    return 'AgentState(agentId: $agentId, status: $status, priority: $priority, '
           'healthScore: $healthScore, retryCount: $retryCount)';
  }
}

/// Registry entry for tracking agents
class AgentRegistryEntry extends Equatable {
  const AgentRegistryEntry({
    required this.agentId,
    required this.agentType,
    required this.state,
    required this.registrationTime,
    this.lastHealthCheck,
    this.totalHealthChecks = 0,
    this.totalErrors = 0,
    this.averageResponseTime = 0.0,
    this.lastActivity,
  });

  final String agentId;
  final String agentType;
  final AgentState state;
  final DateTime registrationTime;
  final DateTime? lastHealthCheck;
  final int totalHealthChecks;
  final int totalErrors;
  final double averageResponseTime; // in milliseconds
  final DateTime? lastActivity;

  /// Creates a new registry entry with updated values
  AgentRegistryEntry copyWith({
    String? agentId,
    String? agentType,
    AgentState? state,
    DateTime? registrationTime,
    DateTime? lastHealthCheck,
    int? totalHealthChecks,
    int? totalErrors,
    double? averageResponseTime,
    DateTime? lastActivity,
  }) {
    return AgentRegistryEntry(
      agentId: agentId ?? this.agentId,
      agentType: agentType ?? this.agentType,
      state: state ?? this.state,
      registrationTime: registrationTime ?? this.registrationTime,
      lastHealthCheck: lastHealthCheck ?? this.lastHealthCheck,
      totalHealthChecks: totalHealthChecks ?? this.totalHealthChecks,
      totalErrors: totalErrors ?? this.totalErrors,
      averageResponseTime: averageResponseTime ?? this.averageResponseTime,
      lastActivity: lastActivity ?? this.lastActivity,
    );
  }

  /// Updates health check metrics
  AgentRegistryEntry updateHealthMetrics({
    required double responseTime,
    required bool wasHealthy,
  }) {
    final newTotalChecks = totalHealthChecks + 1;
    final newAverageResponseTime = 
        ((averageResponseTime * totalHealthChecks) + responseTime) / newTotalChecks;
    
    return copyWith(
      lastHealthCheck: DateTime.now(),
      totalHealthChecks: newTotalChecks,
      totalErrors: wasHealthy ? totalErrors : totalErrors + 1,
      averageResponseTime: newAverageResponseTime,
      lastActivity: DateTime.now(),
    );
  }

  /// Calculates health score based on metrics
  double calculateHealthScore() {
    if (totalHealthChecks == 0) return 1.0;
    
    final errorRate = totalErrors / totalHealthChecks;
    final responseTimeScore = averageResponseTime > 1000 ? 0.5 : 1.0;
    final errorScore = 1.0 - errorRate;
    
    return (responseTimeScore * 0.3 + errorScore * 0.7).clamp(0.0, 1.0);
  }

  @override
  List<Object?> get props => [
    agentId,
    agentType,
    state,
    registrationTime,
    lastHealthCheck,
    totalHealthChecks,
    totalErrors,
    averageResponseTime,
    lastActivity,
  ];

  @override
  String toString() {
    return 'AgentRegistryEntry(agentId: $agentId, agentType: $agentType, '
           'state: ${state.status}, healthScore: ${calculateHealthScore()})';
  }
}