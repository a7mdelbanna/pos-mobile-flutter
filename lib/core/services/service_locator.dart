import 'dart:async';
import 'package:get_it/get_it.dart';
import 'package:logger/logger.dart';

import '../interfaces/i_agent.dart';
import '../interfaces/i_health_check.dart';
import '../agents/master_orchestrator_agent.dart';
import 'message_bus.dart';

/// Service locator configuration
class ServiceLocatorConfig {
  const ServiceLocatorConfig({
    this.enableLogging = true,
    this.logLevel = Level.info,
    this.enableHealthChecks = true,
    this.healthCheckInterval = const Duration(seconds: 30),
    this.allowOverrides = false,
    this.enableAsyncInitialization = true,
  });

  final bool enableLogging;
  final Level logLevel;
  final bool enableHealthChecks;
  final Duration healthCheckInterval;
  final bool allowOverrides;
  final bool enableAsyncInitialization;
}

/// Service registration metadata
class ServiceRegistration {
  const ServiceRegistration({
    required this.serviceType,
    required this.implementationType,
    required this.lifecycle,
    required this.registrationTime,
    this.dependencies = const [],
    this.tags = const {},
    this.initializeAsync = false,
  });

  final Type serviceType;
  final Type implementationType;
  final ServiceLifecycle lifecycle;
  final DateTime registrationTime;
  final List<Type> dependencies;
  final Map<String, dynamic> tags;
  final bool initializeAsync;
  
  @override
  String toString() {
    return 'ServiceRegistration($serviceType -> $implementationType, lifecycle: $lifecycle)';
  }
}

/// Service lifecycle management
enum ServiceLifecycle {
  /// New instance created every time
  transient,
  
  /// Single instance for the application lifetime
  singleton,
  
  /// Single instance per scope/request
  scoped,
  
  /// Factory method that returns instances
  factory,
}

/// Service health information
class ServiceHealth {
  const ServiceHealth({
    required this.serviceName,
    required this.isHealthy,
    required this.lastCheckTime,
    this.error,
    this.responseTime,
    this.details = const {},
  });

  final String serviceName;
  final bool isHealthy;
  final DateTime lastCheckTime;
  final String? error;
  final Duration? responseTime;
  final Map<String, dynamic> details;

  @override
  String toString() {
    return 'ServiceHealth($serviceName: ${isHealthy ? 'healthy' : 'unhealthy'})';
  }
}

/// Enhanced service locator with agent management capabilities
class ServiceLocator {
  ServiceLocator._internal();
  
  static final ServiceLocator _instance = ServiceLocator._internal();
  static ServiceLocator get instance => _instance;
  
  static GetIt get I => GetIt.instance;
  
  final Map<Type, ServiceRegistration> _registrations = {};
  final Map<Type, ServiceHealth> _serviceHealth = {};
  final Logger _logger = Logger();
  
  bool _isInitialized = false;
  bool _isDisposed = false;
  ServiceLocatorConfig? _config;
  Timer? _healthCheckTimer;
  
  MasterOrchestratorAgent? _orchestrator;
  MessageBus? _messageBus;

  /// Initialize the service locator
  Future<void> initialize({ServiceLocatorConfig? config}) async {
    if (_isInitialized) {
      _logger.w('ServiceLocator is already initialized');
      return;
    }
    
    if (_isDisposed) {
      throw StateError('ServiceLocator has been disposed and cannot be reinitialized');
    }

    _config = config ?? const ServiceLocatorConfig();
    
    _logger.i('Initializing ServiceLocator with config: $_config');
    
    try {
      // Initialize core services
      await _initializeCoreServices();
      
      // Start health monitoring
      if (_config!.enableHealthChecks) {
        _startHealthMonitoring();
      }
      
      _isInitialized = true;
      _logger.i('ServiceLocator initialized successfully');
      
    } catch (e, stackTrace) {
      _logger.e('Failed to initialize ServiceLocator', error: e, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// Register a transient service
  void registerTransient<TInterface, TImplementation extends TInterface>([
    String? instanceName,
    List<Type> dependencies = const [],
    Map<String, dynamic> tags = const {},
  ]) {
    _registerService<TInterface, TImplementation>(
      ServiceLifecycle.transient,
      instanceName: instanceName,
      dependencies: dependencies,
      tags: tags,
    );
  }

  /// Register a singleton service
  void registerSingleton<TInterface, TImplementation extends TInterface>(
    TImplementation instance, {
    String? instanceName,
    List<Type> dependencies = const [],
    Map<String, dynamic> tags = const {},
    bool signalsReady = false,
  }) {
    _validateNotDisposed();
    
    final registration = ServiceRegistration(
      serviceType: TInterface,
      implementationType: TImplementation,
      lifecycle: ServiceLifecycle.singleton,
      registrationTime: DateTime.now(),
      dependencies: dependencies,
      tags: tags,
    );
    
    _registrations[TInterface] = registration;
    
    I.registerSingleton<TInterface>(
      instance,
      instanceName: instanceName,
      signalsReady: signalsReady,
    );
    
    _logger.d('Registered singleton: $registration');
  }

  /// Register a lazy singleton service
  void registerLazySingleton<TInterface, TImplementation extends TInterface>(
    TImplementation Function() factory, {
    String? instanceName,
    List<Type> dependencies = const [],
    Map<String, dynamic> tags = const {},
  }) {
    _registerService<TInterface, TImplementation>(
      ServiceLifecycle.singleton,
      factory: factory,
      instanceName: instanceName,
      dependencies: dependencies,
      tags: tags,
    );
  }

  /// Register a factory service
  void registerFactory<TInterface, TImplementation extends TInterface>(
    TImplementation Function() factory, {
    String? instanceName,
    List<Type> dependencies = const [],
    Map<String, dynamic> tags = const {},
  }) {
    _registerService<TInterface, TImplementation>(
      ServiceLifecycle.factory,
      factory: factory,
      instanceName: instanceName,
      dependencies: dependencies,
      tags: tags,
    );
  }

  /// Register an agent with the orchestrator
  Future<bool> registerAgent<T extends IAgent>(
    T Function() agentFactory, {
    String? instanceName,
    List<Type> dependencies = const [],
    Map<String, dynamic> tags = const {},
    bool autoStart = true,
  }) async {
    _validateNotDisposed();
    
    if (_orchestrator == null) {
      throw StateError('Master Orchestrator is not available');
    }
    
    try {
      // Create the agent instance
      final agent = agentFactory();
      
      // Register the agent service
      registerSingleton<T>(
        agent,
        instanceName: instanceName,
        dependencies: dependencies,
        tags: {
          ...tags,
          'isAgent': true,
          'agentType': agent.agentType,
          'priority': agent.priority.name,
        },
      );
      
      // Register with orchestrator
      final success = await _orchestrator!.registerAgent(agent);
      
      if (success) {
        _logger.i('Agent ${agent.agentName} registered successfully');
      } else {
        _logger.e('Failed to register agent ${agent.agentName} with orchestrator');
      }
      
      return success;
      
    } catch (e, stackTrace) {
      _logger.e('Error registering agent', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Get a service instance
  T get<T extends Object>({String? instanceName}) {
    _validateNotDisposed();
    
    try {
      return I.get<T>(instanceName: instanceName);
    } catch (e) {
      _logger.e('Failed to get service ${T.toString()}: $e');
      rethrow;
    }
  }

  /// Get a service instance asynchronously
  Future<T> getAsync<T extends Object>({String? instanceName}) async {
    _validateNotDisposed();
    
    try {
      return await I.getAsync<T>(instanceName: instanceName);
    } catch (e) {
      _logger.e('Failed to get async service ${T.toString()}: $e');
      rethrow;
    }
  }

  /// Check if a service is registered
  bool isRegistered<T extends Object>({String? instanceName}) {
    return I.isRegistered<T>(instanceName: instanceName);
  }

  /// Unregister a service
  Future<bool> unregister<T extends Object>({String? instanceName}) async {
    _validateNotDisposed();
    
    try {
      final success = await I.unregister<T>(instanceName: instanceName);
      if (success) {
        _registrations.remove(T);
        _serviceHealth.remove(T);
        _logger.d('Unregistered service: ${T.toString()}');
      }
      return success;
    } catch (e) {
      _logger.e('Failed to unregister service ${T.toString()}: $e');
      return false;
    }
  }

  /// Get all registered services information
  List<ServiceRegistration> getAllRegistrations() {
    return _registrations.values.toList();
  }

  /// Get services by tag
  List<ServiceRegistration> getServicesByTag(String key, [dynamic value]) {
    return _registrations.values
        .where((reg) => 
            reg.tags.containsKey(key) && 
            (value == null || reg.tags[key] == value))
        .toList();
  }

  /// Get all registered agents
  List<ServiceRegistration> getAllAgents() {
    return getServicesByTag('isAgent', true);
  }

  /// Get service health information
  List<ServiceHealth> getServicesHealth() {
    return _serviceHealth.values.toList();
  }

  /// Get system health summary
  Future<Map<String, dynamic>> getSystemHealth() async {
    final healthyServices = _serviceHealth.values.where((h) => h.isHealthy).length;
    final totalServices = _serviceHealth.length;
    
    final orchestratorHealth = _orchestrator != null 
        ? await _orchestrator!.performHealthCheck()
        : null;
    
    return {
      'timestamp': DateTime.now().toIso8601String(),
      'servicesRegistered': _registrations.length,
      'servicesHealthy': healthyServices,
      'servicesTotal': totalServices,
      'orchestratorHealth': orchestratorHealth?.status.name,
      'orchestratorScore': orchestratorHealth?.score,
      'messageBusStats': _messageBus?.stats.toMap(),
    };
  }

  /// Reset the service locator
  Future<void> reset() async {
    _logger.i('Resetting ServiceLocator');
    
    try {
      // Stop health monitoring
      _healthCheckTimer?.cancel();
      _healthCheckTimer = null;
      
      // Reset GetIt
      await I.reset();
      
      // Clear internal state
      _registrations.clear();
      _serviceHealth.clear();
      _orchestrator = null;
      _messageBus = null;
      
      _isInitialized = false;
      
      _logger.i('ServiceLocator reset complete');
      
    } catch (e, stackTrace) {
      _logger.e('Error during ServiceLocator reset', error: e, stackTrace: stackTrace);
    }
  }

  /// Dispose the service locator
  Future<void> dispose() async {
    if (_isDisposed) return;
    
    _logger.i('Disposing ServiceLocator');
    
    try {
      // Stop health monitoring
      _healthCheckTimer?.cancel();
      
      // Dispose orchestrator
      if (_orchestrator != null) {
        await _orchestrator!.dispose();
      }
      
      // Dispose message bus
      if (_messageBus != null) {
        await _messageBus!.dispose();
      }
      
      // Reset GetIt
      await I.reset();
      
      // Clear state
      _registrations.clear();
      _serviceHealth.clear();
      
      _isDisposed = true;
      _isInitialized = false;
      
      _logger.i('ServiceLocator disposed');
      
    } catch (e, stackTrace) {
      _logger.e('Error disposing ServiceLocator', error: e, stackTrace: stackTrace);
    }
  }

  // Private methods

  void _registerService<TInterface, TImplementation extends TInterface>(
    ServiceLifecycle lifecycle, {
    TImplementation Function()? factory,
    String? instanceName,
    List<Type> dependencies = const [],
    Map<String, dynamic> tags = const {},
  }) {
    _validateNotDisposed();
    
    final registration = ServiceRegistration(
      serviceType: TInterface,
      implementationType: TImplementation,
      lifecycle: lifecycle,
      registrationTime: DateTime.now(),
      dependencies: dependencies,
      tags: tags,
    );
    
    _registrations[TInterface] = registration;
    
    switch (lifecycle) {
      case ServiceLifecycle.transient:
        I.registerTransient<TInterface, TImplementation>(instanceName: instanceName);
        break;
      
      case ServiceLifecycle.singleton:
        if (factory != null) {
          I.registerLazySingleton<TInterface>(factory, instanceName: instanceName);
        } else {
          I.registerLazySingleton<TInterface, TImplementation>(instanceName: instanceName);
        }
        break;
      
      case ServiceLifecycle.scoped:
        // GetIt doesn't have scoped services, treat as transient
        I.registerTransient<TInterface, TImplementation>(instanceName: instanceName);
        break;
      
      case ServiceLifecycle.factory:
        if (factory != null) {
          I.registerFactory<TInterface>(factory, instanceName: instanceName);
        } else {
          I.registerFactory<TInterface, TImplementation>(instanceName: instanceName);
        }
        break;
    }
    
    _logger.d('Registered service: $registration');
  }

  Future<void> _initializeCoreServices() async {
    // Initialize message bus
    _messageBus = MessageBus(
      config: const MessageBusConfig(
        enableMetrics: true,
        logLevel: Level.info,
      ),
      logger: _logger,
    );
    
    registerSingleton<MessageBus>(_messageBus!);
    
    // Initialize master orchestrator
    _orchestrator = MasterOrchestratorAgent(
      messageBus: _messageBus,
      config: const OrchestratorConfig(
        enablePerformanceMetrics: true,
      ),
      logger: _logger,
    );
    
    registerSingleton<MasterOrchestratorAgent>(_orchestrator!);
    
    // Initialize the orchestrator
    await _orchestrator!.initialize();
    await _orchestrator!.start();
    
    _logger.i('Core services initialized');
  }

  void _startHealthMonitoring() {
    _healthCheckTimer = Timer.periodic(_config!.healthCheckInterval, (_) {
      _performHealthChecks();
    });
    
    _logger.d('Health monitoring started with interval: ${_config!.healthCheckInterval}');
  }

  Future<void> _performHealthChecks() async {
    if (_isDisposed) return;
    
    final healthCheckTasks = <Future<void>>[];
    
    // Check all registered services that implement IHealthCheck
    for (final registration in _registrations.values) {
      if (registration.serviceType == IHealthCheck || 
          _isHealthCheckService(registration.implementationType)) {
        healthCheckTasks.add(_checkServiceHealth(registration));
      }
    }
    
    // Wait for all health checks to complete
    await Future.wait(healthCheckTasks, eagerError: false);
  }

  Future<void> _checkServiceHealth(ServiceRegistration registration) async {
    try {
      final service = I.get(type: registration.serviceType);
      
      if (service is IHealthCheck) {
        final startTime = DateTime.now();
        final result = await service.performHealthCheck();
        final responseTime = DateTime.now().difference(startTime);
        
        _serviceHealth[registration.serviceType] = ServiceHealth(
          serviceName: registration.serviceType.toString(),
          isHealthy: result.isOperational,
          lastCheckTime: DateTime.now(),
          responseTime: responseTime,
          details: result.details,
        );
      }
    } catch (e) {
      _serviceHealth[registration.serviceType] = ServiceHealth(
        serviceName: registration.serviceType.toString(),
        isHealthy: false,
        lastCheckTime: DateTime.now(),
        error: e.toString(),
      );
      
      _logger.w('Health check failed for ${registration.serviceType}: $e');
    }
  }

  bool _isHealthCheckService(Type type) {
    // This is a simplified check - in a real implementation,
    // you'd use reflection or maintain a registry of health check services
    return type.toString().contains('Agent') || 
           type.toString().contains('Service');
  }

  void _validateNotDisposed() {
    if (_isDisposed) {
      throw StateError('ServiceLocator has been disposed');
    }
  }
}

/// Extension methods for easier service registration
extension ServiceLocatorExtensions on ServiceLocator {
  /// Register multiple services at once
  Future<void> registerServices(List<Function()> registrations) async {
    for (final registration in registrations) {
      await registration();
    }
  }

  /// Register all agents from a list
  Future<List<bool>> registerAgents(List<IAgent Function()> agentFactories) async {
    final results = <bool>[];
    
    for (final factory in agentFactories) {
      final result = await registerAgent(factory);
      results.add(result);
    }
    
    return results;
  }

  /// Wait for all services to be ready
  Future<void> waitForServices(List<Type> serviceTypes, {Duration timeout = const Duration(seconds: 30)}) async {
    final completer = Completer<void>();
    Timer? timeoutTimer;
    
    void checkServices() {
      final allReady = serviceTypes.every((type) => I.isRegistered(type: type));
      if (allReady && !completer.isCompleted) {
        timeoutTimer?.cancel();
        completer.complete();
      }
    }
    
    // Set up timeout
    timeoutTimer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.completeError(TimeoutException('Services not ready within timeout', timeout));
      }
    });
    
    // Check periodically
    Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (completer.isCompleted) {
        timer.cancel();
        return;
      }
      checkServices();
    });
    
    // Initial check
    checkServices();
    
    return completer.future;
  }
}

/// Global service locator instance
final serviceLocator = ServiceLocator.instance;