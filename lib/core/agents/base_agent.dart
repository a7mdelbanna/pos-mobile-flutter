import 'dart:async';
import 'dart:math';
import 'package:rxdart/rxdart.dart';
import 'package:logger/logger.dart';
import 'package:uuid/uuid.dart';

import '../interfaces/i_agent.dart';
import '../interfaces/i_message_handler.dart';
import '../interfaces/i_health_check.dart';
import '../services/message_bus.dart';
import 'agent_state.dart';

/// Base agent implementation with common functionality
abstract class BaseAgent implements IAgent, IMessageHandler, IHealthCheck {
  BaseAgent({
    required String agentName,
    required String agentType,
    required AgentPriority priority,
    List<String> dependencies = const [],
    MessageBus? messageBus,
    Logger? logger,
    HealthCheckConfig? healthConfig,
  }) : _agentName = agentName,
       _agentType = agentType,
       _priority = priority,
       _dependencies = List.unmodifiable(dependencies),
       _messageBus = messageBus,
       _logger = logger ?? Logger(),
       _healthConfig = healthConfig ?? _getDefaultHealthConfig(priority) {
    _initialize();
  }

  static const Uuid _uuid = Uuid();
  
  // Core properties
  final String _agentId = _uuid.v4();
  final String _agentName;
  final String _agentType;
  final AgentPriority _priority;
  final List<String> _dependencies;
  final MessageBus? _messageBus;
  final Logger _logger;
  final HealthCheckConfig _healthConfig;

  // State management
  late AgentState _currentState;
  final BehaviorSubject<AgentState> _stateController = BehaviorSubject<AgentState>();
  
  // Health monitoring
  Timer? _healthCheckTimer;
  StreamSubscription? _continuousMonitoringSubscription;
  final List<HealthResult> _healthHistory = [];
  static const int _maxHealthHistory = 100;
  
  // Message handling
  final Map<String, StreamSubscription> _messageSubscriptions = {};
  final Map<String, int> _messagePriorities = {};
  
  // Retry and error handling
  Timer? _retryTimer;
  int _initializationAttempts = 0;
  static const int _maxInitializationAttempts = 3;
  
  // Circuit breaker pattern
  int _failureCount = 0;
  DateTime? _lastFailureTime;
  bool _circuitBreakerOpen = false;
  static const int _failureThreshold = 5;
  static const Duration _circuitBreakerTimeout = Duration(minutes: 5);

  // Getters
  @override
  String get agentId => _agentId;
  
  @override
  String get agentName => _agentName;
  
  @override
  String get agentType => _agentType;
  
  @override
  AgentPriority get priority => _priority;
  
  @override
  List<String> get dependencies => _dependencies;
  
  @override
  AgentState get currentState => _currentState;
  
  @override
  Stream<AgentState> get stateStream => _stateController.stream;
  
  @override
  String get healthCheckId => _agentId;
  
  @override
  String get healthCheckName => _agentName;
  
  @override
  Duration get healthCheckInterval => _healthConfig.interval;
  
  @override
  bool get supportsContinuousMonitoring => _healthConfig.enableContinuousMonitoring;

  void _initialize() {
    _currentState = AgentState(
      agentId: _agentId,
      status: AgentStatus.uninitialized,
      priority: _priority,
      lastStatusChange: DateTime.now(),
      dependencies: _dependencies,
      metadata: {
        'agentName': _agentName,
        'agentType': _agentType,
        'createdAt': DateTime.now().toIso8601String(),
      },
    );
    
    _stateController.add(_currentState);
    _logger.i('Agent $_agentName ($_agentId) created');
  }

  @override
  Future<bool> initialize() async {
    if (_currentState.status == AgentStatus.disposed) {
      _logger.e('Cannot initialize disposed agent $_agentName');
      return false;
    }

    if (_circuitBreakerOpen) {
      if (_shouldCloseCircuitBreaker()) {
        _closeCircuitBreaker();
      } else {
        _logger.w('Circuit breaker is open for agent $_agentName');
        return false;
      }
    }

    _transitionToState(AgentStatus.initializing);
    _initializationAttempts++;
    
    try {
      _logger.i('Initializing agent $_agentName (attempt $_initializationAttempts/$_maxInitializationAttempts)');
      
      // Check dependencies
      if (!await _checkDependencies()) {
        throw Exception('Dependencies not ready');
      }
      
      // Perform agent-specific initialization
      await onInitialize();
      
      // Set up message subscriptions
      await _setupMessageHandling();
      
      // Transition to ready state
      _transitionToState(AgentStatus.ready);
      _resetFailureCount();
      _initializationAttempts = 0;
      
      _logger.i('Agent $_agentName initialized successfully');
      return true;
      
    } catch (e, stackTrace) {
      _logger.e('Failed to initialize agent $_agentName', error: e, stackTrace: stackTrace);
      
      final errorType = _classifyError(e);
      _transitionToState(
        AgentStatus.error,
        errorMessage: e.toString(),
        errorType: errorType,
      );
      
      _recordFailure();
      
      // Schedule retry if recoverable and within retry limits
      if (_shouldRetryInitialization(errorType)) {
        await _scheduleInitializationRetry();
      }
      
      return false;
    }
  }

  @override
  Future<void> start() async {
    if (_currentState.status != AgentStatus.ready) {
      throw StateError('Agent must be in ready state to start. Current state: ${_currentState.status}');
    }

    try {
      _logger.i('Starting agent $_agentName');
      
      // Start health monitoring
      await _startHealthMonitoring();
      
      // Perform agent-specific startup
      await onStart();
      
      _logger.i('Agent $_agentName started successfully');
      
    } catch (e, stackTrace) {
      _logger.e('Failed to start agent $_agentName', error: e, stackTrace: stackTrace);
      
      final errorType = _classifyError(e);
      _transitionToState(
        AgentStatus.error,
        errorMessage: e.toString(),
        errorType: errorType,
      );
      
      _recordFailure();
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    if (_currentState.status == AgentStatus.disposed || 
        _currentState.status == AgentStatus.uninitialized) {
      return;
    }

    try {
      _logger.i('Stopping agent $_agentName');
      
      // Cancel retry timer
      _retryTimer?.cancel();
      _retryTimer = null;
      
      // Stop health monitoring
      await _stopHealthMonitoring();
      
      // Perform agent-specific cleanup
      await onStop();
      
      // Clean up message subscriptions
      await _cleanupMessageHandling();
      
      _transitionToState(AgentStatus.ready);
      _logger.i('Agent $_agentName stopped successfully');
      
    } catch (e, stackTrace) {
      _logger.e('Error stopping agent $_agentName', error: e, stackTrace: stackTrace);
      
      final errorType = _classifyError(e);
      _transitionToState(
        AgentStatus.error,
        errorMessage: e.toString(),
        errorType: errorType,
      );
    }
  }

  @override
  Future<void> dispose() async {
    if (_currentState.status == AgentStatus.disposed) {
      return;
    }

    _logger.i('Disposing agent $_agentName');
    
    try {
      // Stop if running
      if (_currentState.isActive) {
        await stop();
      }
      
      // Perform agent-specific disposal
      await onDispose();
      
      // Clean up all resources
      await _cleanup();
      
      _transitionToState(AgentStatus.disposed);
      _logger.i('Agent $_agentName disposed successfully');
      
    } catch (e, stackTrace) {
      _logger.e('Error disposing agent $_agentName', error: e, stackTrace: stackTrace);
      // Force disposal even if cleanup fails
      _transitionToState(AgentStatus.disposed);
    } finally {
      await _stateController.close();
    }
  }

  @override
  Future<bool> restart() async {
    _logger.i('Restarting agent $_agentName');
    
    try {
      if (_currentState.isActive) {
        await stop();
      }
      
      // Reset circuit breaker if enough time has passed
      if (_circuitBreakerOpen && _shouldCloseCircuitBreaker()) {
        _closeCircuitBreaker();
      }
      
      final initialized = await initialize();
      if (initialized) {
        await start();
        return true;
      }
      
      return false;
      
    } catch (e, stackTrace) {
      _logger.e('Failed to restart agent $_agentName', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  @override
  bool canHandle(String messageType) {
    return subscribedTopics.contains(messageType);
  }

  @override
  Future<Map<String, dynamic>?> handleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  ) async {
    if (!_currentState.isActive) {
      throw StateError('Agent $_agentName is not active (status: ${_currentState.status})');
    }

    if (_circuitBreakerOpen) {
      throw StateError('Circuit breaker is open for agent $_agentName');
    }

    _transitionToState(AgentStatus.busy);
    
    try {
      final result = await onHandleMessage(messageType, data, correlationId: correlationId);
      _transitionToState(AgentStatus.ready);
      return result;
      
    } catch (e, stackTrace) {
      _logger.e('Error handling message in agent $_agentName', error: e, stackTrace: stackTrace);
      
      final errorType = _classifyError(e);
      _transitionToState(
        AgentStatus.error,
        errorMessage: e.toString(),
        errorType: errorType,
      );
      
      _recordFailure();
      rethrow;
    }
  }

  @override
  Future<String?> handleMessage(Message message) async {
    try {
      final result = await handleMessage(
        message.topic,
        message.data,
        correlationId: message.correlationId,
      );
      
      // Send response if requested
      if (message.replyTo != null && result != null && _messageBus != null) {
        await _messageBus!.respond(
          correlationId: message.correlationId ?? message.id,
          data: result,
          senderId: _agentId,
        );
      }
      
      return null; // Success
      
    } catch (e) {
      return e.toString(); // Error
    }
  }

  @override
  int getPriorityFor(String topic) {
    return _messagePriorities[topic] ?? _priority.value;
  }

  @override
  Future<HealthResult> performHealthCheck() async {
    final startTime = DateTime.now();
    
    try {
      if (_currentState.status == AgentStatus.disposed) {
        return HealthResult.critical(
          responseTime: Duration.zero,
          reason: 'Agent is disposed',
        );
      }

      if (_circuitBreakerOpen) {
        return HealthResult.unhealthy(
          responseTime: DateTime.now().difference(startTime),
          reason: 'Circuit breaker is open',
          recommendations: ['Wait for circuit breaker timeout', 'Check error logs'],
        );
      }

      // Perform agent-specific health check
      final result = await onPerformHealthCheck();
      
      // Record health result
      _recordHealthResult(result);
      
      return result;
      
    } catch (e, stackTrace) {
      _logger.e('Health check failed for agent $_agentName', error: e, stackTrace: stackTrace);
      
      final result = HealthResult.fromError(
        error: e,
        responseTime: DateTime.now().difference(startTime),
        stackTrace: stackTrace,
      );
      
      _recordHealthResult(result);
      return result;
    }
  }

  @override
  Stream<HealthResult>? startContinuousMonitoring() {
    if (!supportsContinuousMonitoring) return null;
    
    return Stream.periodic(healthCheckInterval)
        .asyncMap((_) => performHealthCheck())
        .takeWhile((_) => _currentState.status != AgentStatus.disposed);
  }

  @override
  Future<void> stopContinuousMonitoring() async {
    await _continuousMonitoringSubscription?.cancel();
    _continuousMonitoringSubscription = null;
  }

  // Abstract methods for subclasses to implement
  
  /// Perform agent-specific initialization
  Future<void> onInitialize();
  
  /// Perform agent-specific startup operations
  Future<void> onStart() async {}
  
  /// Perform agent-specific stop operations
  Future<void> onStop() async {}
  
  /// Perform agent-specific disposal
  Future<void> onDispose() async {}
  
  /// Handle incoming messages
  Future<Map<String, dynamic>?> onHandleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  );
  
  /// Perform agent-specific health check
  Future<HealthResult> onPerformHealthCheck();

  // Protected methods for subclasses

  /// Send a message via the message bus
  Future<void> sendMessage({
    required String topic,
    required Map<String, dynamic> data,
    MessageType type = MessageType.event,
    MessagePriority priority = MessagePriority.normal,
    String? correlationId,
    Map<String, String> headers = const {},
  }) async {
    if (_messageBus == null) {
      throw StateError('Message bus not available');
    }

    await _messageBus!.publish(
      topic: topic,
      data: data,
      type: type,
      priority: priority,
      correlationId: correlationId,
      senderId: _agentId,
      headers: headers,
    );
  }

  /// Send a request and wait for response
  Future<Message?> sendRequest({
    required String topic,
    required Map<String, dynamic> data,
    MessagePriority priority = MessagePriority.normal,
    Duration? timeout,
    Map<String, String> headers = const {},
  }) async {
    if (_messageBus == null) {
      throw StateError('Message bus not available');
    }

    return await _messageBus!.request(
      topic: topic,
      data: data,
      priority: priority,
      senderId: _agentId,
      timeout: timeout,
      headers: headers,
    );
  }

  /// Update agent metadata
  void updateMetadata(Map<String, dynamic> updates) {
    final newMetadata = Map<String, dynamic>.from(_currentState.metadata);
    newMetadata.addAll(updates);
    
    _currentState = _currentState.copyWith(metadata: newMetadata);
    _stateController.add(_currentState);
  }

  /// Log agent activity
  void logActivity(String message, {Level level = Level.info}) {
    _logger.log(level, '[$_agentName] $message');
  }

  // Private methods

  void _transitionToState(
    AgentStatus newStatus, {
    String? errorMessage,
    AgentErrorType? errorType,
    double? healthScore,
  }) {
    try {
      _currentState = _currentState.transitionTo(
        newStatus,
        errorMessage: errorMessage,
        errorType: errorType,
        healthScore: healthScore,
      );
      
      _stateController.add(_currentState);
      _logger.d('Agent $_agentName transitioned to $newStatus');
      
    } catch (e) {
      _logger.e('Invalid state transition for agent $_agentName: $e');
    }
  }

  Future<bool> _checkDependencies() async {
    // TODO: Implement dependency checking logic
    // This would typically check with the orchestrator
    return true;
  }

  Future<void> _setupMessageHandling() async {
    if (_messageBus == null) return;

    for (final topic in subscribedTopics) {
      final subscriptionId = _messageBus!.subscribe(
        topic: topic,
        handler: this,
        priority: getPriorityFor(topic),
      );
      
      // We can't store the subscription directly since subscribe returns a string ID
      // The MessageBus handles the actual subscription management
    }
  }

  Future<void> _cleanupMessageHandling() async {
    // MessageBus cleanup is handled when the agent is disposed
    // Individual subscriptions are canceled by the MessageBus
  }

  Future<void> _startHealthMonitoring() async {
    _healthCheckTimer?.cancel();
    
    if (healthCheckInterval > Duration.zero) {
      _healthCheckTimer = Timer.periodic(healthCheckInterval, (_) async {
        if (_currentState.status != AgentStatus.disposed) {
          await performHealthCheck();
        }
      });
    }
    
    if (supportsContinuousMonitoring) {
      _continuousMonitoringSubscription = startContinuousMonitoring()?.listen(
        (result) {
          if (result.isFailure && _currentState.status == AgentStatus.ready) {
            _transitionToState(
              AgentStatus.error,
              errorMessage: 'Health check failed: ${result.details['reason']}',
              errorType: AgentErrorType.degraded,
              healthScore: result.score,
            );
          }
        },
        onError: (e, stackTrace) {
          _logger.e('Continuous health monitoring error', error: e, stackTrace: stackTrace);
        },
      );
    }
  }

  Future<void> _stopHealthMonitoring() async {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = null;
    
    await stopContinuousMonitoring();
  }

  void _recordHealthResult(HealthResult result) {
    _healthHistory.add(result);
    
    if (_healthHistory.length > _maxHealthHistory) {
      _healthHistory.removeRange(0, _healthHistory.length - _maxHealthHistory);
    }
    
    // Update current state health score
    _currentState = _currentState.copyWith(healthScore: result.score);
    _stateController.add(_currentState);
  }

  AgentErrorType _classifyError(Object error) {
    final errorString = error.toString().toLowerCase();
    
    if (errorString.contains('timeout') || 
        errorString.contains('network') ||
        errorString.contains('connection')) {
      return AgentErrorType.recoverable;
    }
    
    if (errorString.contains('permission') ||
        errorString.contains('unauthorized') ||
        errorString.contains('authentication')) {
      return AgentErrorType.critical;
    }
    
    if (errorString.contains('memory') ||
        errorString.contains('disk') ||
        errorString.contains('resource')) {
      return AgentErrorType.degraded;
    }
    
    return AgentErrorType.nonRecoverable;
  }

  void _recordFailure() {
    _failureCount++;
    _lastFailureTime = DateTime.now();
    
    if (_failureCount >= _failureThreshold) {
      _openCircuitBreaker();
    }
  }

  void _resetFailureCount() {
    _failureCount = 0;
    _lastFailureTime = null;
  }

  void _openCircuitBreaker() {
    _circuitBreakerOpen = true;
    _logger.w('Circuit breaker opened for agent $_agentName after $_failureCount failures');
  }

  void _closeCircuitBreaker() {
    _circuitBreakerOpen = false;
    _resetFailureCount();
    _logger.i('Circuit breaker closed for agent $_agentName');
  }

  bool _shouldCloseCircuitBreaker() {
    if (!_circuitBreakerOpen) return false;
    if (_lastFailureTime == null) return true;
    
    return DateTime.now().difference(_lastFailureTime!) > _circuitBreakerTimeout;
  }

  bool _shouldRetryInitialization(AgentErrorType errorType) {
    return _initializationAttempts < _maxInitializationAttempts &&
           (errorType == AgentErrorType.recoverable || errorType == AgentErrorType.degraded);
  }

  Future<void> _scheduleInitializationRetry() async {
    final delay = Duration(
      seconds: min(30, pow(2, _initializationAttempts).toInt()),
    );
    
    _logger.i('Scheduling initialization retry for agent $_agentName in ${delay.inSeconds}s');
    
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (_currentState.status != AgentStatus.disposed) {
        initialize();
      }
    });
  }

  Future<void> _cleanup() async {
    // Cancel timers
    _healthCheckTimer?.cancel();
    _retryTimer?.cancel();
    
    // Cancel subscriptions
    await _continuousMonitoringSubscription?.cancel();
    
    // Clear collections
    _healthHistory.clear();
    _messagePriorities.clear();
  }

  static HealthCheckConfig _getDefaultHealthConfig(AgentPriority priority) {
    switch (priority) {
      case AgentPriority.critical:
        return HealthCheckConfig.critical();
      case AgentPriority.high:
        return HealthCheckConfig.high();
      case AgentPriority.medium:
        return HealthCheckConfig.normal();
      case AgentPriority.low:
        return HealthCheckConfig.low();
    }
  }
}