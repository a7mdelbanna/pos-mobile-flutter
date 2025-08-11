import 'dart:async';
import 'package:logger/logger.dart';

import '../services/service_locator.dart';
import '../services/message_bus.dart';
import '../services/database_service.dart';
import '../../data/models/auth_credentials.dart';
import '../../data/models/database_config.dart';
import 'auth_license_manager_agent.dart';

/// Example usage of the Authentication & License Manager Agent
class AuthLicenseManagerExample {
  static Future<void> demonstrateUsage() async {
    final logger = Logger();
    logger.i('Starting Authentication & License Manager Agent Demo');

    try {
      // Initialize service locator
      await serviceLocator.initialize();

      // Create database service (mocked for example)
      final databaseService = _createMockDatabaseService();
      serviceLocator.registerSingleton<DatabaseService>(databaseService);

      // Get message bus from service locator
      final messageBus = serviceLocator.get<MessageBus>();

      // Create and register the Auth & License Manager Agent
      final authAgent = AuthLicenseManagerAgent(
        databaseService: databaseService,
        messageBus: messageBus,
        config: const AuthLicenseConfig(
          sessionCheckInterval: Duration(minutes: 2),
          licenseCheckInterval: Duration(minutes: 30),
          autoLogoutTimeout: Duration(minutes: 15),
          enableAuditLogging: true,
          enableBiometrics: true,
          maxConcurrentSessions: 2,
          offlineModeEnabled: true,
        ),
        logger: logger,
      );

      // Register the agent with service locator
      await serviceLocator.registerAgent<AuthLicenseManagerAgent>(
        () => authAgent,
        autoStart: true,
      );

      logger.i('Auth & License Manager Agent registered and started');

      // Demonstrate authentication flow
      await _demonstrateAuthFlow(messageBus, logger);

      // Demonstrate license management
      await _demonstrateLicenseManagement(messageBus, logger);

      // Demonstrate security features
      await _demonstrateSecurityFeatures(messageBus, logger);

      // Wait for some time to see periodic tasks
      logger.i('Waiting for periodic tasks...');
      await Future.delayed(const Duration(seconds: 10));

      // Get system health
      final healthResult = await authAgent.performHealthCheck();
      logger.i('Auth Agent Health: ${healthResult.status} (Score: ${healthResult.score})');

    } catch (e, stackTrace) {
      logger.e('Demo failed', error: e, stackTrace: stackTrace);
    } finally {
      // Cleanup
      await serviceLocator.dispose();
      logger.i('Demo completed');
    }
  }

  static Future<void> _demonstrateAuthFlow(MessageBus messageBus, Logger logger) async {
    logger.i('=== Demonstrating Authentication Flow ===');

    // 1. Login with username/password
    logger.i('1. Testing login with username/password');
    final loginResult = await messageBus.request(
      topic: 'auth.login',
      data: {
        'username': 'testuser',
        'password': 'TestPassword123!',
        'rememberMe': true,
        'biometricEnabled': false,
        'deviceId': 'test-device-123',
      },
      timeout: const Duration(seconds: 10),
    );

    if (loginResult != null && loginResult.data['success'] == true) {
      logger.i('Login successful!');
      final sessionData = loginResult.data['session'] as Map<String, dynamic>;
      logger.i('Session ID: ${sessionData['sessionId']}');
      logger.i('User: ${sessionData['user']['username']}');

      // 2. Validate session
      logger.i('2. Validating session');
      final validateResult = await messageBus.request(
        topic: 'auth.validate',
        data: {},
        timeout: const Duration(seconds: 5),
      );

      if (validateResult != null && validateResult.data['valid'] == true) {
        logger.i('Session is valid');
      } else {
        logger.w('Session validation failed');
      }

      // 3. Check user permissions
      logger.i('3. Checking user permissions');
      final permissionResult = await messageBus.request(
        topic: 'user.permissions.check',
        data: {'permission': 'sales.process'},
        timeout: const Duration(seconds: 5),
      );

      if (permissionResult != null && permissionResult.data['success'] == true) {
        final hasPermission = permissionResult.data['hasPermission'] as bool;
        logger.i('User has sales.process permission: $hasPermission');
      }

      // 4. Extend session
      logger.i('4. Extending session');
      final extendResult = await messageBus.request(
        topic: 'session.extend',
        data: {
          'sessionId': sessionData['sessionId'],
          'extensionMinutes': 30,
        },
        timeout: const Duration(seconds: 5),
      );

      if (extendResult != null && extendResult.data['success'] == true) {
        logger.i('Session extended successfully');
      }

      // 5. Refresh session
      logger.i('5. Refreshing session');
      final refreshResult = await messageBus.request(
        topic: 'auth.refresh',
        data: {},
        timeout: const Duration(seconds: 5),
      );

      if (refreshResult != null && refreshResult.data['success'] == true) {
        logger.i('Session refreshed successfully');
      }

      // 6. Logout
      logger.i('6. Logging out');
      final logoutResult = await messageBus.request(
        topic: 'auth.logout',
        data: {},
        timeout: const Duration(seconds: 5),
      );

      if (logoutResult != null && logoutResult.data['success'] == true) {
        logger.i('Logout successful');
      }

    } else {
      logger.e('Login failed: ${loginResult?.data['error'] ?? 'Unknown error'}');
    }
  }

  static Future<void> _demonstrateLicenseManagement(MessageBus messageBus, Logger logger) async {
    logger.i('=== Demonstrating License Management ===');

    // 1. Verify device license
    logger.i('1. Verifying device license');
    final verifyResult = await messageBus.request(
      topic: 'license.verify',
      data: {},
      timeout: const Duration(seconds: 10),
    );

    if (verifyResult != null) {
      final isValid = verifyResult.data['valid'] as bool;
      logger.i('License verification result: $isValid');
      
      if (isValid) {
        final license = verifyResult.data['license'] as Map<String, dynamic>?;
        if (license != null) {
          logger.i('License Key: ${license['licenseKey']}');
          logger.i('License Type: ${license['licenseType']}');
          logger.i('Expiry Date: ${license['expiryDate']}');
        }
      }
    }

    // 2. Get license status
    logger.i('2. Getting license status');
    final statusResult = await messageBus.request(
      topic: 'license.status',
      data: {},
      timeout: const Duration(seconds: 5),
    );

    if (statusResult != null) {
      final status = statusResult.data['status'] as String;
      final daysUntilExpiry = statusResult.data['daysUntilExpiry'] as int?;
      
      logger.i('License Status: $status');
      if (daysUntilExpiry != null) {
        logger.i('Days until expiry: $daysUntilExpiry');
      }

      final warnings = statusResult.data['warnings'] as List?;
      if (warnings != null && warnings.isNotEmpty) {
        logger.w('License warnings: ${warnings.join(', ')}');
      }

      final errors = statusResult.data['errors'] as List?;
      if (errors != null && errors.isNotEmpty) {
        logger.e('License errors: ${errors.join(', ')}');
      }
    }
  }

  static Future<void> _demonstrateSecurityFeatures(MessageBus messageBus, Logger logger) async {
    logger.i('=== Demonstrating Security Features ===');

    // 1. Test biometric authentication setup
    logger.i('1. Testing biometric authentication');
    
    // First login to establish a session
    await messageBus.request(
      topic: 'auth.login',
      data: {
        'username': 'testuser',
        'password': 'TestPassword123!',
        'rememberMe': true,
        'biometricEnabled': false,
        'deviceId': 'test-device-123',
      },
    );

    // Try to enable biometric auth
    final enableBiometricResult = await messageBus.request(
      topic: 'auth.biometric.enable',
      data: {},
      timeout: const Duration(seconds: 10),
    );

    if (enableBiometricResult != null) {
      final success = enableBiometricResult.data['success'] as bool;
      logger.i('Biometric enable result: $success');
      
      if (!success) {
        final error = enableBiometricResult.data['error'] as String?;
        logger.w('Biometric enable failed: $error');
      }
    }

    // 2. Get security audit log
    logger.i('2. Retrieving security audit log');
    final auditResult = await messageBus.request(
      topic: 'security.audit',
      data: {
        'limit': 10,
        'eventType': null, // Get all event types
      },
      timeout: const Duration(seconds: 5),
    );

    if (auditResult != null && auditResult.data['success'] == true) {
      final entries = auditResult.data['entries'] as List;
      final count = auditResult.data['count'] as int;
      
      logger.i('Retrieved $count audit entries:');
      for (final entry in entries.take(5)) {
        final entryMap = entry as Map<String, dynamic>;
        logger.i('  ${entryMap['timestamp']}: ${entryMap['eventType']}');
      }
    }

    // 3. Test failed login attempts (rate limiting)
    logger.i('3. Testing rate limiting with failed login attempts');
    for (int i = 0; i < 3; i++) {
      final failResult = await messageBus.request(
        topic: 'auth.login',
        data: {
          'username': 'testuser',
          'password': 'WrongPassword',
          'rememberMe': false,
          'biometricEnabled': false,
        },
        timeout: const Duration(seconds: 5),
      );

      if (failResult != null) {
        final success = failResult.data['success'] as bool;
        final error = failResult.data['error'] as String?;
        logger.i('Failed login attempt ${i + 1}: $success, Error: $error');
      }
    }
  }

  static DatabaseService _createMockDatabaseService() {
    // Create a mock database service for demonstration
    // In a real application, this would connect to SQL Server
    return MockDatabaseService();
  }
}

/// Mock database service for demonstration purposes
class MockDatabaseService implements DatabaseService {
  MockDatabaseService();

  @override
  Future<bool> initialize([DatabaseConfig? config]) async {
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> query(String sql, [List<dynamic>? parameters]) async {
    // Mock responses based on SQL queries
    if (sql.contains('Users') && sql.contains('Username')) {
      return [
        {
          'UserID': '1',
          'Username': 'testuser',
          'PasswordHash': 'hashed_password_here',
          'Role': 'cashier',
          'IsActive': 1,
          'CreatedDate': DateTime.now().subtract(const Duration(days: 30)).toIso8601String(),
          'LastLoginDate': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
        }
      ];
    }
    
    if (sql.contains('DeviceLicenses') && sql.contains('DeviceID')) {
      return [
        {
          'DeviceID': 'test-device-123',
          'LicenseKey': 'TEST-1234-ABCD-5678',
          'UserID': '1',
          'ActivationDate': DateTime.now().subtract(const Duration(days: 10)).toIso8601String(),
          'ExpiryDate': DateTime.now().add(const Duration(days: 355)).toIso8601String(),
          'IsActive': 1,
          'LicenseType': 'standard',
          'MaxConcurrentSessions': 2,
          'Features': 'pos.basic_sales,pos.returns,inventory.view',
          'ValidationCount': 5,
          'LastValidationDate': DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(),
        }
      ];
    }

    // Default response for health check queries
    if (sql.contains('SELECT 1')) {
      return [{'1': 1}];
    }

    return [];
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    return 1; // Mock successful insert
  }

  @override
  Future<int> update(String table, Map<String, dynamic> values, {String? where, List<dynamic>? whereArgs}) async {
    return 1; // Mock successful update
  }

  @override
  Future<int> delete(String table, {String? where, List<dynamic>? whereArgs}) async {
    return 1; // Mock successful delete
  }

  @override
  Future<void> close() async {
    // Mock close
  }

  @override
  bool get isOpen => true;

  @override
  DatabaseConfig? get config => null;
}

/// Main function to run the example
void main() async {
  await AuthLicenseManagerExample.demonstrateUsage();
}