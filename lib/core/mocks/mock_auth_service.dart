import 'dart:async';
import 'package:logger/logger.dart';

import '../../data/models/user.dart';
import '../../data/models/auth_credentials.dart';
import '../../data/models/device_license.dart';
import '../../data/models/auth_session.dart';
import '../services/auth_service.dart';
import 'demo_data.dart';

/// Mock authentication service for demo purposes
class MockAuthService implements AuthService {
  MockAuthService({Logger? logger})
      : _logger = logger ?? Logger();

  final Logger _logger;
  final StreamController<AuthSession?> _sessionController = StreamController<AuthSession?>.broadcast();
  
  AuthSession? _currentSession;
  bool _isInitialized = false;

  @override
  AuthSession? get currentSession => _currentSession;

  @override
  Stream<AuthSession?> get sessionStream => _sessionController.stream;

  @override
  bool get isAuthenticated => _currentSession?.isValid ?? false;

  @override
  User? get currentUser => _currentSession?.user;

  @override
  DeviceLicense? get deviceLicense => DemoData.deviceLicense;

  @override
  String? get deviceId => 'DEMO-DEVICE-001';

  /// Mock initialization - always succeeds
  Future<void> initialize() async {
    if (_isInitialized) return;

    _logger.i('Initializing MockAuthService');
    
    // Simulate initialization delay
    await Future.delayed(const Duration(milliseconds: 500));
    
    _isInitialized = true;
    _logger.i('MockAuthService initialized successfully');
  }

  @override
  Future<AuthResult> login(AuthCredentials credentials) async {
    try {
      _logger.i('Mock login attempt for user: ${credentials.username}');

      // Simulate network delay
      await Future.delayed(const Duration(milliseconds: 800));

      // Validate credentials format
      final validation = credentials.validate();
      if (!validation.isValid) {
        return AuthResult.failure(error: validation.errorMessage);
      }

      // Find user in demo data
      final user = DemoData.getUserByUsername(credentials.username);
      if (user == null) {
        return AuthResult.failure(error: 'User not found');
      }

      // For demo purposes, accept any password for demo users
      // Or check if it matches common demo passwords
      final validPasswords = ['demo', 'password', '123456', credentials.username];
      if (!validPasswords.contains(credentials.password)) {
        return AuthResult.failure(error: 'Invalid password. Try: demo, password, 123456, or username');
      }

      // Create mock session
      final session = AuthSession(
        sessionId: 'mock_session_${DateTime.now().millisecondsSinceEpoch}',
        user: user,
        deviceLicense: DemoData.deviceLicense,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(hours: 8)),
        accessToken: 'mock_access_token_${user.username}',
        refreshToken: 'mock_refresh_token_${user.username}',
        sessionType: credentials.biometricEnabled ? SessionType.biometric : SessionType.standard,
        metadata: {
          'mockMode': true,
          'demoUser': true,
        },
      );

      _currentSession = session;
      _sessionController.add(_currentSession);

      _logger.i('Mock authentication successful for user: ${user.username}');
      
      return AuthResult.success(
        session: session,
        user: user,
        metadata: {
          'demoMode': true,
          'userRole': user.role.name,
        },
      );

    } catch (e, stackTrace) {
      _logger.e('Mock login error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Authentication failed: ${e.toString()}');
    }
  }

  @override
  Future<AuthResult> loginWithBiometrics(String username) async {
    try {
      _logger.i('Mock biometric login for user: $username');

      // Simulate biometric auth delay
      await Future.delayed(const Duration(milliseconds: 1200));

      // Find user
      final user = DemoData.getUserByUsername(username);
      if (user == null) {
        return AuthResult.failure(error: 'User not found');
      }

      // Create biometric session
      final session = AuthSession(
        sessionId: 'mock_bio_session_${DateTime.now().millisecondsSinceEpoch}',
        user: user,
        deviceLicense: DemoData.deviceLicense,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(hours: 4)),
        accessToken: 'mock_bio_access_token_${user.username}',
        refreshToken: 'mock_bio_refresh_token_${user.username}',
        sessionType: SessionType.biometric,
        metadata: {
          'mockMode': true,
          'biometricAuth': true,
        },
      );

      _currentSession = session;
      _sessionController.add(_currentSession);

      _logger.i('Mock biometric authentication successful');
      
      return AuthResult.success(
        session: session,
        user: user,
        metadata: {
          'demoMode': true,
          'biometricAuth': true,
          'biometricTypes': ['fingerprint', 'face'],
        },
      );

    } catch (e, stackTrace) {
      _logger.e('Mock biometric login error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Biometric authentication failed');
    }
  }

  @override
  Future<void> logout() async {
    try {
      _logger.i('Mock logout for user: ${_currentSession?.user.username}');

      if (_currentSession != null) {
        // Simulate logout processing
        await Future.delayed(const Duration(milliseconds: 300));
        
        _currentSession = null;
        _sessionController.add(null);
        
        _logger.i('Mock logout successful');
      }
    } catch (e, stackTrace) {
      _logger.e('Mock logout error', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<AuthResult> refreshSession() async {
    try {
      if (_currentSession == null) {
        return AuthResult.failure(error: 'No active session to refresh');
      }

      _logger.d('Mock session refresh for user: ${_currentSession!.user.username}');

      // Simulate refresh delay
      await Future.delayed(const Duration(milliseconds: 400));

      // Create refreshed session
      _currentSession = _currentSession!.refresh(
        newAccessToken: 'mock_refreshed_access_${DateTime.now().millisecondsSinceEpoch}',
        newRefreshToken: 'mock_refreshed_refresh_${DateTime.now().millisecondsSinceEpoch}',
      );

      _sessionController.add(_currentSession);

      _logger.d('Mock session refresh successful');
      
      return AuthResult.success(session: _currentSession);

    } catch (e, stackTrace) {
      _logger.e('Mock session refresh error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Failed to refresh session');
    }
  }

  @override
  Future<bool> validateSession() async {
    try {
      if (_currentSession == null) return false;

      // For demo purposes, sessions are always valid
      // In real app, this would check token expiry, etc.
      final isValid = _currentSession!.isValid;
      
      if (!isValid) {
        _logger.w('Mock session validation failed - session expired');
        await logout();
        return false;
      }

      return true;

    } catch (e, stackTrace) {
      _logger.e('Mock session validation error', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  @override
  Future<AuthResult> enableBiometricAuth() async {
    try {
      if (_currentSession == null) {
        return AuthResult.failure(error: 'No active session');
      }

      _logger.i('Mock enable biometric auth for user: ${_currentSession!.user.username}');

      // Simulate biometric setup
      await Future.delayed(const Duration(milliseconds: 1000));

      return AuthResult.success(metadata: {
        'biometricEnabled': true,
        'biometricTypes': ['fingerprint', 'face'],
      });

    } catch (e, stackTrace) {
      _logger.e('Mock enable biometric auth error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Failed to enable biometric authentication');
    }
  }

  @override
  Future<void> disableBiometricAuth() async {
    try {
      if (_currentSession == null) return;

      _logger.i('Mock disable biometric auth for user: ${_currentSession!.user.username}');
      
      // Simulate operation
      await Future.delayed(const Duration(milliseconds: 300));

    } catch (e, stackTrace) {
      _logger.e('Mock disable biometric auth error', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<bool> verifyDeviceLicense() async {
    try {
      _logger.i('Mock device license verification');

      // Simulate license check
      await Future.delayed(const Duration(milliseconds: 200));

      // For demo, license is always valid
      return true;

    } catch (e, stackTrace) {
      _logger.e('Mock license verification error', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  @override
  Future<bool> canAuthenticateOffline(String username) async {
    // For demo, all users can authenticate offline
    return DemoData.getUserByUsername(username) != null;
  }

  @override
  Future<AuthResult> authenticateOffline(AuthCredentials credentials) async {
    try {
      _logger.i('Mock offline authentication for user: ${credentials.username}');

      // Simulate offline auth processing
      await Future.delayed(const Duration(milliseconds: 600));

      // Find user
      final user = DemoData.getUserByUsername(credentials.username);
      if (user == null) {
        return AuthResult.failure(error: 'No offline credentials available');
      }

      // Create offline session with limited capabilities
      final session = AuthSession(
        sessionId: 'mock_offline_session_${DateTime.now().millisecondsSinceEpoch}',
        user: user.copyWith(role: UserRole.viewer), // Limited role for offline
        deviceLicense: DemoData.deviceLicense,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(hours: 2)), // Shorter duration
        accessToken: 'mock_offline_access_token',
        sessionType: SessionType.temporary,
        metadata: {
          'offlineMode': true,
          'limitedFeatures': true,
        },
      );

      _currentSession = session;
      _sessionController.add(_currentSession);

      _logger.i('Mock offline authentication successful');
      
      return AuthResult.success(
        session: session, 
        user: user,
        metadata: {
          'offlineMode': true,
          'limitedFeatures': true,
        },
      );

    } catch (e, stackTrace) {
      _logger.e('Mock offline authentication error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Offline authentication failed');
    }
  }

  /// Helper method to get current user (for compatibility)
  Future<User?> getCurrentUser() async {
    return currentUser;
  }

  /// Helper method to check if user has specific role
  bool hasRole(UserRole role) {
    return currentUser?.role == role;
  }

  /// Helper method to check if user has minimum role level
  bool hasMinimumRole(UserRole minRole) {
    if (currentUser == null) return false;
    
    final currentRoleIndex = UserRole.values.indexOf(currentUser!.role);
    final minRoleIndex = UserRole.values.indexOf(minRole);
    
    return currentRoleIndex >= minRoleIndex;
  }

  @override
  Future<void> dispose() async {
    try {
      await _sessionController.close();
      _logger.i('MockAuthService disposed');
    } catch (e) {
      _logger.e('Error disposing MockAuthService: $e');
    }
  }
}