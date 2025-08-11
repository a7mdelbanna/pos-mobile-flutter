import 'dart:async';
import 'package:get_it/get_it.dart';
import 'package:logger/logger.dart';

import '../interfaces/i_agent.dart';
import '../interfaces/i_health_check.dart';
import 'service_locator.dart';
import '../mocks/mock_auth_service.dart';
import '../mocks/mock_database_service.dart';
import '../mocks/mock_message_bus.dart';
import '../../data/models/auth_credentials.dart';

/// Mock service locator for demo mode
class MockServiceLocator {
  MockServiceLocator._internal();
  
  static final MockServiceLocator _instance = MockServiceLocator._internal();
  static MockServiceLocator get instance => _instance;
  
  static GetIt get I => GetIt.instance;
  
  final Logger _logger = Logger();
  bool _isInitialized = false;
  bool _isDisposed = false;
  
  MockAuthService? _mockAuthService;
  MockDatabaseService? _mockDatabaseService;
  MockMessageBus? _mockMessageBus;

  /// Initialize mock services for demo mode
  Future<void> initializeMockMode({ServiceLocatorConfig? config}) async {
    if (_isInitialized) {
      _logger.w('MockServiceLocator is already initialized');
      return;
    }
    
    if (_isDisposed) {
      throw StateError('MockServiceLocator has been disposed and cannot be reinitialized');
    }

    final mockConfig = config ?? const ServiceLocatorConfig(
      enableLogging: true,
      enableHealthChecks: false, // Disable for demo to avoid complexity
      allowOverrides: true,
    );
    
    _logger.i('Initializing MockServiceLocator in DEMO MODE');
    
    try {
      // Clear any existing registrations
      if (I.isRegistered<MockAuthService>()) {
        await I.unregister<MockAuthService>();
      }
      if (I.isRegistered<MockDatabaseService>()) {
        await I.unregister<MockDatabaseService>();
      }
      if (I.isRegistered<MockMessageBus>()) {
        await I.unregister<MockMessageBus>();
      }

      // Initialize mock services
      await _initializeMockServices();
      
      _isInitialized = true;
      _logger.i('MockServiceLocator initialized successfully - DEMO MODE ACTIVE');
      
    } catch (e, stackTrace) {
      _logger.e('Failed to initialize MockServiceLocator', error: e, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// Initialize all mock services
  Future<void> _initializeMockServices() async {
    // Initialize mock message bus
    _mockMessageBus = MockMessageBus(
      config: const MessageBusConfig(
        enableMetrics: true,
        logLevel: Level.info,
      ),
      logger: _logger,
    );
    await _mockMessageBus!.initialize();
    I.registerSingleton<MockMessageBus>(_mockMessageBus!);
    
    // Initialize mock database service
    _mockDatabaseService = MockDatabaseService(logger: _logger);
    await _mockDatabaseService!.initialize();
    await _mockDatabaseService!.connect(); // Auto-connect in demo mode
    I.registerSingleton<MockDatabaseService>(_mockDatabaseService!);
    
    // Initialize mock auth service
    _mockAuthService = MockAuthService(logger: _logger);
    await _mockAuthService!.initialize();
    I.registerSingleton<MockAuthService>(_mockAuthService!);
    
    _logger.i('Mock services initialized and registered');
  }

  /// Register a mock service
  void registerMockSingleton<TInterface, TImplementation extends TInterface>(
    TImplementation instance, {
    String? instanceName,
  }) {
    I.registerSingleton<TInterface>(
      instance,
      instanceName: instanceName,
      signalsReady: false,
    );
    _logger.d('Registered mock singleton: $TInterface -> $TImplementation');
  }

  /// Register a mock factory
  void registerMockFactory<TInterface>(
    TInterface Function() factory, {
    String? instanceName,
  }) {
    I.registerFactory<TInterface>(
      factory,
      instanceName: instanceName,
    );
    _logger.d('Registered mock factory: $TInterface');
  }

  /// Get a mock service instance
  T getMock<T extends Object>({String? instanceName}) {
    try {
      return I.get<T>(instanceName: instanceName);
    } catch (e) {
      _logger.e('Failed to get mock service ${T.toString()}: $e');
      rethrow;
    }
  }

  /// Check if a mock service is registered
  bool isMockRegistered<T extends Object>({String? instanceName}) {
    return I.isRegistered<T>(instanceName: instanceName);
  }

  /// Get mock auth service
  MockAuthService? get authService => _mockAuthService;

  /// Get mock database service
  MockDatabaseService? get databaseService => _mockDatabaseService;

  /// Get mock message bus
  MockMessageBus? get messageBus => _mockMessageBus;

  /// Mock login with demo credentials
  Future<bool> mockLogin({
    String username = 'demo',
    String password = 'demo',
  }) async {
    if (_mockAuthService == null) {
      _logger.e('Mock auth service not initialized');
      return false;
    }

    try {
      final credentials = AuthCredentials(
        username: username,
        password: password,
        deviceId: 'DEMO-DEVICE-001',
        rememberMe: true,
      );

      final result = await _mockAuthService!.login(credentials);
      
      if (result.success) {
        _logger.i('Mock login successful for user: $username');
        return true;
      } else {
        _logger.w('Mock login failed: ${result.error}');
        return false;
      }
    } catch (e, stackTrace) {
      _logger.e('Mock login error', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Get mock system health
  Future<Map<String, dynamic>> getMockSystemHealth() async {
    final authHealthy = _mockAuthService != null;
    final dbHealthy = _mockDatabaseService?.isConnected ?? false;
    final messageBusHealthy = await _mockMessageBus?.healthCheck() ?? false;

    return {
      'timestamp': DateTime.now().toIso8601String(),
      'demoMode': true,
      'mockServices': {
        'auth': authHealthy,
        'database': dbHealthy,
        'messageBus': messageBusHealthy,
      },
      'servicesRegistered': [
        if (_mockAuthService != null) 'MockAuthService',
        if (_mockDatabaseService != null) 'MockDatabaseService',
        if (_mockMessageBus != null) 'MockMessageBus',
      ],
      'isHealthy': authHealthy && dbHealthy && messageBusHealthy,
    };
  }

  /// Reset all mock services
  Future<void> resetMockServices() async {
    _logger.i('Resetting mock services');
    
    try {
      // Reset mock message bus
      if (_mockMessageBus != null) {
        _mockMessageBus!.clearAll();
      }
      
      // Disconnect database
      if (_mockDatabaseService != null) {
        await _mockDatabaseService!.disconnect();
      }
      
      // Logout from auth service
      if (_mockAuthService != null) {
        await _mockAuthService!.logout();
      }
      
      _logger.i('Mock services reset complete');
      
    } catch (e, stackTrace) {
      _logger.e('Error resetting mock services', error: e, stackTrace: stackTrace);
    }
  }

  /// Dispose mock services
  Future<void> dispose() async {
    if (_isDisposed) return;
    
    _logger.i('Disposing MockServiceLocator');
    
    try {
      // Dispose mock services
      if (_mockAuthService != null) {
        await _mockAuthService!.dispose();
        _mockAuthService = null;
      }
      
      if (_mockDatabaseService != null) {
        await _mockDatabaseService!.dispose();
        _mockDatabaseService = null;
      }
      
      if (_mockMessageBus != null) {
        await _mockMessageBus!.dispose();
        _mockMessageBus = null;
      }
      
      // Reset GetIt
      await I.reset();
      
      _isDisposed = true;
      _isInitialized = false;
      
      _logger.i('MockServiceLocator disposed');
      
    } catch (e, stackTrace) {
      _logger.e('Error disposing MockServiceLocator', error: e, stackTrace: stackTrace);
    }
  }

  /// Check if in demo mode
  bool get isDemoMode => _isInitialized && !_isDisposed;

  /// Get demo mode info
  Map<String, dynamic> get demoModeInfo => {
    'isDemoMode': isDemoMode,
    'servicesInitialized': _isInitialized,
    'servicesDisposed': _isDisposed,
    'availableServices': [
      if (_mockAuthService != null) 'Authentication',
      if (_mockDatabaseService != null) 'Database',
      if (_mockMessageBus != null) 'MessageBus',
    ],
    'demoCredentials': {
      'username': 'admin, manager, cashier, or auditor',
      'password': 'demo, password, 123456, or username',
    },
    'features': [
      'Full UI navigation',
      'Mock data responses',
      'No backend required',
      'Safe for demonstrations',
    ],
  };
}