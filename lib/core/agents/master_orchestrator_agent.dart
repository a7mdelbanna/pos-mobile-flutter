import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'package:collection/collection.dart';
import 'package:rxdart/rxdart.dart';
import 'package:logger/logger.dart';

import '../interfaces/i_agent.dart';
import '../interfaces/i_message_handler.dart';
import '../interfaces/i_health_check.dart';
import '../services/message_bus.dart';
import 'base_agent.dart';
import 'agent_state.dart';

/// Configuration for the Master Orchestrator
class OrchestratorConfig {
  const OrchestratorConfig({
    this.maxConcurrentInitializations = 5,
    this.healthCheckInterval = const Duration(seconds: 30),
    this.dependencyCheckTimeout = const Duration(seconds: 10),
    this.shutdownGracePeriod = const Duration(seconds: 30),
    this.maxRestartAttempts = 3,
    this.restartBackoffMultiplier = 2.0,
    this.maxRestartBackoff = const Duration(minutes: 5),
    this.circuitBreakerThreshold = 5,
    this.circuitBreakerTimeout = const Duration(minutes: 2),
    this.enablePerformanceMetrics = true,
    this.metricsReportingInterval = const Duration(minutes: 1),
  });

  final int maxConcurrentInitializations;
  final Duration healthCheckInterval;
  final Duration dependencyCheckTimeout;
  final Duration shutdownGracePeriod;
  final int maxRestartAttempts;
  final double restartBackoffMultiplier;
  final Duration maxRestartBackoff;
  final int circuitBreakerThreshold;
  final Duration circuitBreakerTimeout;
  final bool enablePerformanceMetrics;
  final Duration metricsReportingInterval;
}

/// System-wide performance metrics
class SystemMetrics {
  SystemMetrics({
    this.totalAgents = 0,
    this.activeAgents = 0,
    this.healthyAgents = 0,
    this.errorAgents = 0,
    this.averageHealthScore = 0.0,
    this.totalMessages = 0,
    this.messagesPerSecond = 0.0,
    this.averageResponseTime = 0.0,
    this.systemUptime = Duration.zero,
    this.memoryUsage = 0,
  });

  int totalAgents;
  int activeAgents;
  int healthyAgents;
  int errorAgents;
  double averageHealthScore;
  int totalMessages;
  double messagesPerSecond;
  double averageResponseTime;
  Duration systemUptime;
  int memoryUsage;

  Map<String, dynamic> toMap() {
    return {
      'totalAgents': totalAgents,
      'activeAgents': activeAgents,
      'healthyAgents': healthyAgents,
      'errorAgents': errorAgents,
      'averageHealthScore': averageHealthScore,
      'totalMessages': totalMessages,
      'messagesPerSecond': messagesPerSecond,
      'averageResponseTime': averageResponseTime,
      'systemUptimeSeconds': systemUptime.inSeconds,
      'memoryUsage': memoryUsage,
    };
  }

  @override
  String toString() {
    return 'SystemMetrics(agents: $totalAgents ($activeAgents active, $healthyAgents healthy), '
           'avgHealth: ${averageHealthScore.toStringAsFixed(2)}, '
           'msgs/sec: ${messagesPerSecond.toStringAsFixed(1)}, '
           'uptime: ${systemUptime.inMinutes}m)';
  }
}

/// Master Orchestrator Agent that manages all other agents
class MasterOrchestratorAgent extends BaseAgent {
  MasterOrchestratorAgent({
    MessageBus? messageBus,
    OrchestratorConfig? config,
    Logger? logger,
  }) : _config = config ?? const OrchestratorConfig(),
       _messageBus = messageBus ?? MessageBus(),
       super(
         agentName: 'Master Orchestrator',
         agentType: 'orchestrator',
         priority: AgentPriority.critical,
         messageBus: messageBus,
         logger: logger,
       );

  final OrchestratorConfig _config;
  final MessageBus _messageBus;

  // Agent registry
  final Map<String, IAgent> _agents = <String, IAgent>{};
  final Map<String, AgentRegistryEntry> _registry = <String, AgentRegistryEntry>{};
  final BehaviorSubject<Map<String, AgentRegistryEntry>> _registryController = 
      BehaviorSubject<Map<String, AgentRegistryEntry>>.seeded({});

  // Dependency graph
  final Map<String, Set<String>> _dependencyGraph = <String, Set<String>>{};
  final Map<String, Set<String>> _dependents = <String, Set<String>>{};

  // Startup management
  final Queue<String> _initializationQueue = Queue<String>();
  final Set<String> _currentlyInitializing = <String>{};
  int _maxConcurrentInitializations = 3;

  // Health monitoring
  final Map<String, Timer> _healthCheckTimers = <String, Timer>{};
  final Map<String, StreamSubscription> _agentStateSubscriptions = <String, StreamSubscription>{};
  
  // Circuit breaker pattern
  final Map<String, int> _agentFailureCounts = <String, int>{};
  final Map<String, DateTime> _agentLastFailures = <String, DateTime>{};
  final Set<String> _circuitBreakerOpenAgents = <String>{};

  // Performance metrics
  SystemMetrics _systemMetrics = SystemMetrics();
  final BehaviorSubject<SystemMetrics> _metricsController = 
      BehaviorSubject<SystemMetrics>.seeded(SystemMetrics());
  Timer? _metricsTimer;
  DateTime? _systemStartTime;

  // Getters
  @override
  List<String> get subscribedTopics => [
    'agent.register',
    'agent.unregister',
    'agent.health',
    'system.shutdown',
    'system.restart',
    'system.status',
    'system.metrics',
  ];

  Map<String, AgentRegistryEntry> get registry => Map.unmodifiable(_registry);
  Stream<Map<String, AgentRegistryEntry>> get registryStream => _registryController.stream;
  SystemMetrics get systemMetrics => _systemMetrics;
  Stream<SystemMetrics> get metricsStream => _metricsController.stream;

  @override
  Future<void> onInitialize() async {
    _systemStartTime = DateTime.now();
    _maxConcurrentInitializations = _config.maxConcurrentInitializations;
    
    logActivity('Initializing Master Orchestrator');
    
    // Start metrics collection if enabled
    if (_config.enablePerformanceMetrics) {
      _startMetricsCollection();
    }
  }

  @override
  Future<void> onStart() async {
    logActivity('Master Orchestrator started');
    
    // Start processing initialization queue
    _processInitializationQueue();
  }

  @override
  Future<void> onStop() async {
    logActivity('Stopping Master Orchestrator');
    
    // Stop all agents gracefully
    await _shutdownAllAgents();
    
    // Cancel all timers and subscriptions
    await _cancelAllTimers();
  }

  @override
  Future<void> onDispose() async {
    logActivity('Disposing Master Orchestrator');
    
    // Close streams
    await _registryController.close();
    await _metricsController.close();
    
    // Dispose message bus
    await _messageBus.dispose();
  }

  @override
  Future<Map<String, dynamic>?> onHandleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  ) async {
    switch (messageType) {
      case 'agent.register':
        return await _handleAgentRegistration(data);
      
      case 'agent.unregister':
        return await _handleAgentUnregistration(data);
      
      case 'agent.health':
        return await _handleHealthCheck(data);
      
      case 'system.shutdown':
        return await _handleSystemShutdown(data);
      
      case 'system.restart':
        return await _handleSystemRestart(data);
      
      case 'system.status':
        return _handleSystemStatus();
      
      case 'system.metrics':
        return _handleSystemMetrics();
      
      default:
        throw ArgumentError('Unknown message type: $messageType');
    }
  }

  @override
  Future<HealthResult> onPerformHealthCheck() async {
    final startTime = DateTime.now();
    
    try {
      final details = <String, dynamic>{};
      final recommendations = <String>[];
      
      // Check registry health
      final totalAgents = _registry.length;
      final healthyAgents = _registry.values
          .where((entry) => entry.state.isHealthy)
          .length;
      
      details['totalAgents'] = totalAgents;
      details['healthyAgents'] = healthyAgents;
      details['activeInitializations'] = _currentlyInitializing.length;
      details['queuedInitializations'] = _initializationQueue.length;
      details['circuitBreakerOpenCount'] = _circuitBreakerOpenAgents.length;
      
      // Calculate health score
      double healthScore = 1.0;
      if (totalAgents > 0) {
        healthScore = healthyAgents / totalAgents;
      }
      
      // Add recommendations based on health
      if (healthScore < 0.7) {
        recommendations.add('System health is degraded');
        recommendations.add('Check failed agents and their logs');
      }
      
      if (_circuitBreakerOpenAgents.isNotEmpty) {
        recommendations.add('Circuit breakers are open for ${_circuitBreakerOpenAgents.length} agents');
        recommendations.add('Investigate root cause of agent failures');
      }
      
      // Determine status
      HealthStatus status;
      if (healthScore >= 0.9) {
        status = HealthStatus.healthy;
      } else if (healthScore >= 0.7) {
        status = HealthStatus.degraded;
      } else if (healthScore >= 0.3) {
        status = HealthStatus.unhealthy;
      } else {
        status = HealthStatus.critical;
      }
      
      final responseTime = DateTime.now().difference(startTime);
      
      return HealthResult(
        status: status,
        timestamp: DateTime.now(),
        responseTime: responseTime,
        details: details,
        recommendations: recommendations,
        score: healthScore,
      );
      
    } catch (e) {
      return HealthResult.fromError(
        error: e,
        responseTime: DateTime.now().difference(startTime),
      );
    }
  }

  /// Register a new agent with the orchestrator
  Future<bool> registerAgent(IAgent agent) async {
    if (_registry.containsKey(agent.agentId)) {
      logActivity('Agent ${agent.agentName} already registered', level: Level.warning);
      return false;
    }

    try {
      logActivity('Registering agent ${agent.agentName} (${agent.agentId})');
      
      // Create registry entry
      final entry = AgentRegistryEntry(
        agentId: agent.agentId,
        agentType: agent.agentType,
        state: agent.currentState,
        registrationTime: DateTime.now(),
      );

      // Store agent and registry entry
      _agents[agent.agentId] = agent;
      _registry[agent.agentId] = entry;
      
      // Build dependency graph
      _buildDependencyGraph(agent);
      
      // Subscribe to agent state changes
      _subscribeToAgentState(agent);
      
      // Add to initialization queue
      _initializationQueue.add(agent.agentId);
      
      // Update registry stream
      _registryController.add(Map.from(_registry));
      
      logActivity('Agent ${agent.agentName} registered successfully');
      
      // Start processing queue
      if (currentState.isActive) {
        unawaited(_processInitializationQueue());
      }
      
      return true;
      
    } catch (e, stackTrace) {
      logActivity('Failed to register agent ${agent.agentName}: $e', level: Level.error);
      _logger.e('Agent registration failed', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Unregister an agent from the orchestrator
  Future<bool> unregisterAgent(String agentId) async {
    final agent = _agents[agentId];
    if (agent == null) {
      logActivity('Attempted to unregister unknown agent $agentId', level: Level.warning);
      return false;
    }

    try {
      logActivity('Unregistering agent ${agent.agentName} ($agentId)');
      
      // Stop the agent
      if (agent.currentState.isActive) {
        await agent.stop();
      }
      
      // Clean up
      await _cleanupAgent(agentId);
      
      // Remove from collections
      _agents.remove(agentId);
      _registry.remove(agentId);
      _initializationQueue.remove(agentId);
      _currentlyInitializing.remove(agentId);
      
      // Update dependency graph
      _removeDependencies(agentId);
      
      // Update registry stream
      _registryController.add(Map.from(_registry));
      
      logActivity('Agent ${agent.agentName} unregistered successfully');
      return true;
      
    } catch (e, stackTrace) {
      logActivity('Failed to unregister agent $agentId: $e', level: Level.error);
      _logger.e('Agent unregistration failed', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Get system health summary
  Future<SystemHealthSummary> getSystemHealthSummary() async {
    final componentResults = <String, HealthResult>{};
    
    // Add orchestrator health
    componentResults[agentId] = await performHealthCheck();
    
    // Add agent health results
    for (final entry in _registry.entries) {
      final agent = _agents[entry.key];
      if (agent != null && agent is IHealthCheck) {
        try {
          componentResults[entry.key] = await agent.performHealthCheck();
        } catch (e) {
          componentResults[entry.key] = HealthResult.critical(
            responseTime: const Duration(seconds: 1),
            reason: 'Health check failed: $e',
          );
        }
      }
    }
    
    return SystemHealthSummary.fromResults(componentResults);
  }

  /// Restart a specific agent
  Future<bool> restartAgent(String agentId) async {
    final agent = _agents[agentId];
    if (agent == null) {
      logActivity('Cannot restart unknown agent $agentId', level: Level.warning);
      return false;
    }

    logActivity('Restarting agent ${agent.agentName}');
    
    try {
      final success = await agent.restart();
      if (success) {
        _resetAgentFailureCount(agentId);
      }
      return success;
    } catch (e, stackTrace) {
      logActivity('Failed to restart agent ${agent.agentName}: $e', level: Level.error);
      _logger.e('Agent restart failed', error: e, stackTrace: stackTrace);
      _recordAgentFailure(agentId);
      return false;
    }
  }

  /// Restart all agents in dependency order
  Future<void> restartAllAgents() async {
    logActivity('Restarting all agents');
    
    // Stop all agents in reverse dependency order
    final stopOrder = _getShutdownOrder();
    for (final agentId in stopOrder) {
      final agent = _agents[agentId];
      if (agent != null && agent.currentState.isActive) {
        try {
          await agent.stop();
        } catch (e) {
          logActivity('Error stopping agent $agentId during restart: $e', level: Level.warning);
        }
      }
    }
    
    // Clear initialization state
    _currentlyInitializing.clear();
    _initializationQueue.clear();
    
    // Add all agents back to initialization queue in dependency order
    final startOrder = _getStartupOrder();
    for (final agentId in startOrder) {
      _initializationQueue.add(agentId);
    }
    
    // Start initialization
    await _processInitializationQueue();
  }

  // Private methods

  Future<Map<String, dynamic>?> _handleAgentRegistration(Map<String, dynamic> data) async {
    // This would typically be handled by the actual registration method
    // For now, return success
    return {'status': 'success', 'message': 'Agent registration handled'};
  }

  Future<Map<String, dynamic>?> _handleAgentUnregistration(Map<String, dynamic> data) async {
    final agentId = data['agentId'] as String?;
    if (agentId == null) {
      return {'status': 'error', 'message': 'Missing agentId'};
    }
    
    final success = await unregisterAgent(agentId);
    return {
      'status': success ? 'success' : 'error',
      'message': success ? 'Agent unregistered' : 'Failed to unregister agent',
    };
  }

  Future<Map<String, dynamic>?> _handleHealthCheck(Map<String, dynamic> data) async {
    final summary = await getSystemHealthSummary();
    return {
      'status': 'success',
      'health': {
        'overallStatus': summary.overallStatus.name,
        'overallScore': summary.overallScore,
        'componentCount': summary.componentResults.length,
        'timestamp': summary.timestamp.toIso8601String(),
        'recommendations': summary.recommendations,
      },
    };
  }

  Future<Map<String, dynamic>?> _handleSystemShutdown(Map<String, dynamic> data) async {
    logActivity('Received system shutdown request');
    
    // Schedule shutdown
    unawaited(_performGracefulShutdown());
    
    return {'status': 'success', 'message': 'System shutdown initiated'};
  }

  Future<Map<String, dynamic>?> _handleSystemRestart(Map<String, dynamic> data) async {
    logActivity('Received system restart request');
    
    // Schedule restart
    unawaited(restartAllAgents());
    
    return {'status': 'success', 'message': 'System restart initiated'};
  }

  Map<String, dynamic> _handleSystemStatus() {
    final uptime = _systemStartTime != null 
        ? DateTime.now().difference(_systemStartTime!)
        : Duration.zero;
    
    return {
      'status': 'success',
      'data': {
        'orchestratorStatus': currentState.status.name,
        'totalAgents': _registry.length,
        'activeAgents': _registry.values.where((e) => e.state.isActive).length,
        'healthyAgents': _registry.values.where((e) => e.state.isHealthy).length,
        'errorAgents': _registry.values.where((e) => e.state.status == AgentStatus.error).length,
        'initializingAgents': _currentlyInitializing.length,
        'queuedAgents': _initializationQueue.length,
        'circuitBreakerOpen': _circuitBreakerOpenAgents.length,
        'systemUptime': uptime.inSeconds,
        'timestamp': DateTime.now().toIso8601String(),
      },
    };
  }

  Map<String, dynamic> _handleSystemMetrics() {
    return {
      'status': 'success',
      'data': _systemMetrics.toMap(),
    };
  }

  void _buildDependencyGraph(IAgent agent) {
    final agentId = agent.agentId;
    final dependencies = agent.dependencies;
    
    _dependencyGraph[agentId] = Set.from(dependencies);
    
    // Build reverse dependency map
    for (final dependency in dependencies) {
      _dependents.putIfAbsent(dependency, () => <String>{}).add(agentId);
    }
  }

  void _removeDependencies(String agentId) {
    // Remove from dependency graph
    final dependencies = _dependencyGraph.remove(agentId) ?? <String>{};
    
    // Remove from dependents
    for (final dependency in dependencies) {
      _dependents[dependency]?.remove(agentId);
      if (_dependents[dependency]?.isEmpty ?? false) {
        _dependents.remove(dependency);
      }
    }
    
    // Remove as a dependency for other agents
    _dependents.remove(agentId);
  }

  void _subscribeToAgentState(IAgent agent) {
    final subscription = agent.stateStream.listen(
      (state) => _onAgentStateChanged(agent.agentId, state),
      onError: (e, stackTrace) {
        logActivity('Error in agent state stream for ${agent.agentName}: $e', level: Level.error);
        _recordAgentFailure(agent.agentId);
      },
    );
    
    _agentStateSubscriptions[agent.agentId] = subscription;
  }

  void _onAgentStateChanged(String agentId, AgentState newState) {
    final entry = _registry[agentId];
    if (entry == null) return;
    
    // Update registry entry
    _registry[agentId] = entry.copyWith(state: newState);
    _registryController.add(Map.from(_registry));
    
    // Handle state-specific logic
    switch (newState.status) {
      case AgentStatus.error:
        _recordAgentFailure(agentId);
        _scheduleAgentRecovery(agentId);
        break;
      
      case AgentStatus.ready:
        _resetAgentFailureCount(agentId);
        _closeCircuitBreaker(agentId);
        break;
      
      case AgentStatus.disposed:
        unawaited(unregisterAgent(agentId));
        break;
      
      default:
        break;
    }
  }

  Future<void> _processInitializationQueue() async {
    while (_initializationQueue.isNotEmpty && 
           _currentlyInitializing.length < _maxConcurrentInitializations &&
           currentState.isActive) {
      
      final agentId = _initializationQueue.removeFirst();
      final agent = _agents[agentId];
      
      if (agent == null || _currentlyInitializing.contains(agentId)) {
        continue;
      }
      
      // Check if dependencies are ready
      if (!_areDependenciesReady(agentId)) {
        // Re-queue for later
        _initializationQueue.add(agentId);
        continue;
      }
      
      _currentlyInitializing.add(agentId);
      
      // Initialize agent asynchronously
      unawaited(_initializeAgent(agentId));
    }
  }

  Future<void> _initializeAgent(String agentId) async {
    final agent = _agents[agentId];
    if (agent == null) {
      _currentlyInitializing.remove(agentId);
      return;
    }

    try {
      logActivity('Initializing agent ${agent.agentName}');
      
      final success = await agent.initialize();
      if (success) {
        await agent.start();
        logActivity('Agent ${agent.agentName} initialized and started successfully');
      } else {
        logActivity('Failed to initialize agent ${agent.agentName}', level: Level.warning);
        _recordAgentFailure(agentId);
      }
      
    } catch (e, stackTrace) {
      logActivity('Error initializing agent ${agent.agentName}: $e', level: Level.error);
      _logger.e('Agent initialization error', error: e, stackTrace: stackTrace);
      _recordAgentFailure(agentId);
      
    } finally {
      _currentlyInitializing.remove(agentId);
      
      // Continue processing queue
      if (currentState.isActive) {
        unawaited(_processInitializationQueue());
      }
    }
  }

  bool _areDependenciesReady(String agentId) {
    final dependencies = _dependencyGraph[agentId] ?? <String>{};
    
    for (final dependencyId in dependencies) {
      final dependencyEntry = _registry[dependencyId];
      if (dependencyEntry == null || !dependencyEntry.state.isActive) {
        return false;
      }
    }
    
    return true;
  }

  void _recordAgentFailure(String agentId) {
    _agentFailureCounts[agentId] = (_agentFailureCounts[agentId] ?? 0) + 1;
    _agentLastFailures[agentId] = DateTime.now();
    
    final failureCount = _agentFailureCounts[agentId]!;
    if (failureCount >= _config.circuitBreakerThreshold) {
      _openCircuitBreaker(agentId);
    }
  }

  void _resetAgentFailureCount(String agentId) {
    _agentFailureCounts.remove(agentId);
    _agentLastFailures.remove(agentId);
  }

  void _openCircuitBreaker(String agentId) {
    _circuitBreakerOpenAgents.add(agentId);
    logActivity('Circuit breaker opened for agent $agentId', level: Level.warning);
    
    // Schedule circuit breaker reset
    Timer(_config.circuitBreakerTimeout, () {
      _closeCircuitBreaker(agentId);
    });
  }

  void _closeCircuitBreaker(String agentId) {
    if (_circuitBreakerOpenAgents.remove(agentId)) {
      logActivity('Circuit breaker closed for agent $agentId');
      _resetAgentFailureCount(agentId);
    }
  }

  void _scheduleAgentRecovery(String agentId) {
    if (_circuitBreakerOpenAgents.contains(agentId)) {
      return; // Don't recover while circuit breaker is open
    }
    
    final attempts = _agentFailureCounts[agentId] ?? 0;
    if (attempts >= _config.maxRestartAttempts) {
      logActivity('Maximum restart attempts reached for agent $agentId', level: Level.error);
      return;
    }
    
    final backoffMs = min(
      _config.maxRestartBackoff.inMilliseconds,
      (1000 * pow(_config.restartBackoffMultiplier, attempts)).round(),
    );
    
    Timer(Duration(milliseconds: backoffMs), () {
      if (currentState.isActive && _agents.containsKey(agentId)) {
        unawaited(restartAgent(agentId));
      }
    });
    
    logActivity('Scheduled recovery for agent $agentId in ${backoffMs}ms');
  }

  List<String> _getStartupOrder() {
    final ordered = <String>[];
    final visited = <String>{};
    final visiting = <String>{};
    
    void visit(String agentId) {
      if (visited.contains(agentId)) return;
      if (visiting.contains(agentId)) {
        throw Exception('Circular dependency detected involving agent $agentId');
      }
      
      visiting.add(agentId);
      
      // Visit dependencies first
      final dependencies = _dependencyGraph[agentId] ?? <String>{};
      for (final dependency in dependencies) {
        visit(dependency);
      }
      
      visiting.remove(agentId);
      visited.add(agentId);
      ordered.add(agentId);
    }
    
    // Visit all agents
    for (final agentId in _agents.keys) {
      if (!visited.contains(agentId)) {
        visit(agentId);
      }
    }
    
    return ordered;
  }

  List<String> _getShutdownOrder() {
    return _getStartupOrder().reversed.toList();
  }

  Future<void> _shutdownAllAgents() async {
    logActivity('Shutting down all agents');
    
    final shutdownOrder = _getShutdownOrder();
    
    for (final agentId in shutdownOrder) {
      final agent = _agents[agentId];
      if (agent != null && agent.currentState.isActive) {
        try {
          await agent.stop().timeout(_config.shutdownGracePeriod);
          logActivity('Agent ${agent.agentName} stopped successfully');
        } catch (e) {
          logActivity('Error stopping agent ${agent.agentName}: $e', level: Level.warning);
        }
      }
    }
  }

  Future<void> _performGracefulShutdown() async {
    try {
      await stop();
      await dispose();
    } catch (e, stackTrace) {
      _logger.e('Error during graceful shutdown', error: e, stackTrace: stackTrace);
    }
  }

  Future<void> _cleanupAgent(String agentId) async {
    // Cancel health check timer
    _healthCheckTimers[agentId]?.cancel();
    _healthCheckTimers.remove(agentId);
    
    // Cancel state subscription
    await _agentStateSubscriptions[agentId]?.cancel();
    _agentStateSubscriptions.remove(agentId);
    
    // Remove from circuit breaker tracking
    _circuitBreakerOpenAgents.remove(agentId);
    _agentFailureCounts.remove(agentId);
    _agentLastFailures.remove(agentId);
  }

  Future<void> _cancelAllTimers() async {
    // Cancel all health check timers
    for (final timer in _healthCheckTimers.values) {
      timer.cancel();
    }
    _healthCheckTimers.clear();
    
    // Cancel metrics timer
    _metricsTimer?.cancel();
    _metricsTimer = null;
    
    // Cancel all state subscriptions
    for (final subscription in _agentStateSubscriptions.values) {
      await subscription.cancel();
    }
    _agentStateSubscriptions.clear();
  }

  void _startMetricsCollection() {
    _metricsTimer = Timer.periodic(_config.metricsReportingInterval, (_) {
      _updateSystemMetrics();
    });
  }

  void _updateSystemMetrics() {
    final uptime = _systemStartTime != null 
        ? DateTime.now().difference(_systemStartTime!)
        : Duration.zero;
    
    final totalAgents = _registry.length;
    final activeAgents = _registry.values.where((e) => e.state.isActive).length;
    final healthyAgents = _registry.values.where((e) => e.state.isHealthy).length;
    final errorAgents = _registry.values.where((e) => e.state.status == AgentStatus.error).length;
    
    double averageHealthScore = 0.0;
    if (totalAgents > 0) {
      final totalHealth = _registry.values
          .map((e) => e.state.healthScore)
          .reduce((a, b) => a + b);
      averageHealthScore = totalHealth / totalAgents;
    }
    
    // Get message bus stats
    final messageBusStats = _messageBus.stats;
    
    _systemMetrics = SystemMetrics(
      totalAgents: totalAgents,
      activeAgents: activeAgents,
      healthyAgents: healthyAgents,
      errorAgents: errorAgents,
      averageHealthScore: averageHealthScore,
      totalMessages: messageBusStats.totalMessagesProcessed,
      messagesPerSecond: _calculateMessagesPerSecond(),
      averageResponseTime: messageBusStats.averageProcessingTime,
      systemUptime: uptime,
      memoryUsage: 0, // Would need platform-specific implementation
    );
    
    _metricsController.add(_systemMetrics);
  }

  double _calculateMessagesPerSecond() {
    // This is a simplified calculation
    // In a real implementation, you'd track messages over time windows
    final stats = _messageBus.stats;
    final uptime = _systemStartTime != null 
        ? DateTime.now().difference(_systemStartTime!).inSeconds
        : 1;
    
    return uptime > 0 ? stats.totalMessagesProcessed / uptime.toDouble() : 0.0;
  }
}