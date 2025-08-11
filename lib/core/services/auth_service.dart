import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:logger/logger.dart';
import 'package:uuid/uuid.dart';

import '../../data/models/user.dart';
import '../../data/models/auth_credentials.dart';
import '../../data/models/device_license.dart';
import '../../data/models/auth_session.dart';
import '../utils/security_utils.dart';
import 'database_service.dart';

/// Result of authentication operations
class AuthResult {
  const AuthResult({
    required this.success,
    this.session,
    this.error,
    this.user,
    this.requiresBiometricSetup = false,
    this.metadata = const {},
  });

  final bool success;
  final AuthSession? session;
  final String? error;
  final User? user;
  final bool requiresBiometricSetup;
  final Map<String, dynamic> metadata;

  factory AuthResult.success({
    AuthSession? session,
    User? user,
    bool requiresBiometricSetup = false,
    Map<String, dynamic> metadata = const {},
  }) {
    return AuthResult(
      success: true,
      session: session,
      user: user,
      requiresBiometricSetup: requiresBiometricSetup,
      metadata: metadata,
    );
  }

  factory AuthResult.failure({
    required String error,
    Map<String, dynamic> metadata = const {},
  }) {
    return AuthResult(
      success: false,
      error: error,
      metadata: metadata,
    );
  }
}

/// Authentication service for managing user sessions and licenses
class AuthService {
  AuthService({
    required DatabaseService databaseService,
    Logger? logger,
  }) : _databaseService = databaseService,
       _logger = logger ?? Logger() {
    _initialize();
  }

  static const String _storageKeyPrefix = 'pos_auth_';
  static const String _sessionKey = '${_storageKeyPrefix}session';
  static const String _credentialsKey = '${_storageKeyPrefix}credentials';
  static const String _deviceIdKey = '${_storageKeyPrefix}device_id';
  static const String _biometricKey = '${_storageKeyPrefix}biometric';
  static const String _licenseKey = '${_storageKeyPrefix}license';

  final DatabaseService _databaseService;
  final Logger _logger;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  final LocalAuthentication _localAuth = LocalAuthentication();
  final Uuid _uuid = const Uuid();

  // Session management
  AuthSession? _currentSession;
  Timer? _sessionTimer;
  Timer? _inactivityTimer;
  final StreamController<AuthSession?> _sessionController = StreamController<AuthSession?>.broadcast();

  // Device information
  String? _deviceId;
  DeviceLicense? _deviceLicense;

  // Rate limiting
  final Map<String, int> _loginAttempts = {};
  static const int _maxLoginAttempts = 5;
  static const Duration _lockoutDuration = Duration(minutes: 15);

  // Getters
  AuthSession? get currentSession => _currentSession;
  Stream<AuthSession?> get sessionStream => _sessionController.stream;
  bool get isAuthenticated => _currentSession?.isValid ?? false;
  User? get currentUser => _currentSession?.user;
  DeviceLicense? get deviceLicense => _deviceLicense;
  String? get deviceId => _deviceId;

  /// Initializes the auth service
  Future<void> _initialize() async {
    try {
      _logger.i('Initializing AuthService');

      // Generate or load device ID
      await _initializeDeviceId();

      // Load cached session
      await _loadCachedSession();

      // Load device license
      await _loadDeviceLicense();

      _logger.i('AuthService initialized successfully');
    } catch (e, stackTrace) {
      _logger.e('Failed to initialize AuthService', error: e, stackTrace: stackTrace);
    }
  }

  /// Authenticates a user with credentials
  Future<AuthResult> login(AuthCredentials credentials) async {
    try {
      _logger.i('Login attempt for user: ${credentials.username}');

      // Validate credentials
      final validation = credentials.validate();
      if (!validation.isValid) {
        return AuthResult.failure(error: validation.errorMessage);
      }

      // Check rate limiting
      if (!_checkRateLimit(credentials.username)) {
        return AuthResult.failure(
          error: 'Too many login attempts. Please try again later.',
        );
      }

      // Handle biometric authentication
      if (credentials.biometricEnabled) {
        final biometricResult = await _authenticateWithBiometrics();
        if (!biometricResult) {
          _recordFailedLogin(credentials.username);
          return AuthResult.failure(error: 'Biometric authentication failed');
        }

        // Load stored credentials for biometric login
        final storedCredentials = await _loadStoredCredentials(credentials.username);
        if (storedCredentials == null) {
          return AuthResult.failure(error: 'No stored credentials found for biometric login');
        }

        // Authenticate with database
        return await _authenticateUser(credentials.copyWith(
          password: '', // Not needed for biometric
        ), useStoredHash: true);
      }

      // Regular password authentication
      return await _authenticateUser(credentials);

    } catch (e, stackTrace) {
      _logger.e('Login error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Authentication failed: ${e.toString()}');
    }
  }

  /// Authenticates with biometric data
  Future<AuthResult> loginWithBiometrics(String username) async {
    try {
      _logger.i('Biometric login attempt for user: $username');

      // Check if biometrics are available
      final isAvailable = await _localAuth.canCheckBiometrics;
      if (!isAvailable) {
        return AuthResult.failure(error: 'Biometric authentication not available');
      }

      // Check if user has biometrics enabled
      final biometricEnabled = await _isBiometricEnabled(username);
      if (!biometricEnabled) {
        return AuthResult.failure(error: 'Biometric authentication not enabled for this user');
      }

      // Perform biometric authentication
      final authenticated = await _authenticateWithBiometrics();
      if (!authenticated) {
        return AuthResult.failure(error: 'Biometric authentication failed');
      }

      // Create biometric credentials
      final credentials = AuthCredentials.biometric(
        username: username,
        deviceId: _deviceId!,
      );

      return await _authenticateUser(credentials, useStoredHash: true);

    } catch (e, stackTrace) {
      _logger.e('Biometric login error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Biometric authentication failed: ${e.toString()}');
    }
  }

  /// Logs out the current user
  Future<void> logout() async {
    try {
      _logger.i('Logging out user: ${_currentSession?.user.username}');

      // Cancel timers
      _sessionTimer?.cancel();
      _inactivityTimer?.cancel();

      // Deactivate current session
      if (_currentSession != null) {
        _currentSession = _currentSession!.deactivate();
        await _saveCachedSession(); // Save deactivated state
        
        // Log session end
        await _logSecurityEvent('LOGOUT', {
          'sessionId': _currentSession!.sessionId,
          'userId': _currentSession!.user.userId,
          'username': _currentSession!.user.username,
          'deviceId': _deviceId,
        });
      }

      // Clear current session
      _currentSession = null;
      _sessionController.add(null);

      // Clear sensitive cached data
      await _clearSessionCache();

      _logger.i('User logged out successfully');

    } catch (e, stackTrace) {
      _logger.e('Logout error', error: e, stackTrace: stackTrace);
    }
  }

  /// Refreshes the current session token
  Future<AuthResult> refreshSession() async {
    try {
      if (_currentSession == null || !_currentSession!.isActive) {
        return AuthResult.failure(error: 'No active session to refresh');
      }

      _logger.d('Refreshing session for user: ${_currentSession!.user.username}');

      // Generate new tokens
      final newAccessToken = SecurityUtils.generateToken(32);
      final newRefreshToken = SecurityUtils.generateToken(32);

      // Refresh the session
      _currentSession = _currentSession!.refresh(
        newAccessToken: newAccessToken,
        newRefreshToken: newRefreshToken,
      );

      // Save updated session
      await _saveCachedSession();

      // Update session stream
      _sessionController.add(_currentSession);

      // Reset session timer
      _resetSessionTimer();

      _logger.d('Session refreshed successfully');
      
      return AuthResult.success(session: _currentSession);

    } catch (e, stackTrace) {
      _logger.e('Session refresh error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Failed to refresh session');
    }
  }

  /// Validates the current session
  Future<bool> validateSession() async {
    try {
      if (_currentSession == null) return false;

      final validation = _currentSession!.validate();
      
      if (!validation.isValid) {
        _logger.w('Session validation failed: ${validation.errorMessage}');
        await logout();
        return false;
      }

      // Check license validity
      if (_deviceLicense != null) {
        final licenseValidation = _deviceLicense!.validate();
        if (!licenseValidation.isValid) {
          _logger.w('License validation failed: ${licenseValidation.errorMessage}');
          await logout();
          return false;
        }
      }

      // Update last activity
      _currentSession = _currentSession!.updateActivity();
      await _saveCachedSession();

      return true;

    } catch (e, stackTrace) {
      _logger.e('Session validation error', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Enables biometric authentication for the current user
  Future<AuthResult> enableBiometricAuth() async {
    try {
      if (_currentSession == null) {
        return AuthResult.failure(error: 'No active session');
      }

      // Check if biometrics are available
      final isAvailable = await _localAuth.canCheckBiometrics;
      if (!isAvailable) {
        return AuthResult.failure(error: 'Biometric authentication not available on this device');
      }

      // Get available biometric types
      final availableBiometrics = await _localAuth.getAvailableBiometrics();
      if (availableBiometrics.isEmpty) {
        return AuthResult.failure(error: 'No biometric methods enrolled on this device');
      }

      // Test biometric authentication
      final authenticated = await _authenticateWithBiometrics();
      if (!authenticated) {
        return AuthResult.failure(error: 'Biometric authentication test failed');
      }

      // Enable biometric auth for user
      await _setBiometricEnabled(_currentSession!.user.username, true);

      _logger.i('Biometric authentication enabled for user: ${_currentSession!.user.username}');
      
      return AuthResult.success(metadata: {
        'biometricTypes': availableBiometrics.map((b) => b.name).toList(),
      });

    } catch (e, stackTrace) {
      _logger.e('Enable biometric auth error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Failed to enable biometric authentication');
    }
  }

  /// Disables biometric authentication for the current user
  Future<void> disableBiometricAuth() async {
    try {
      if (_currentSession == null) return;

      await _setBiometricEnabled(_currentSession!.user.username, false);
      await _clearStoredCredentials(_currentSession!.user.username);

      _logger.i('Biometric authentication disabled for user: ${_currentSession!.user.username}');

    } catch (e, stackTrace) {
      _logger.e('Disable biometric auth error', error: e, stackTrace: stackTrace);
    }
  }

  /// Verifies the device license
  Future<bool> verifyDeviceLicense() async {
    try {
      if (_deviceId == null) {
        _logger.e('Device ID not available for license verification');
        return false;
      }

      // Query license from database
      final result = await _databaseService.query(
        'SELECT * FROM DeviceLicenses WHERE DeviceID = ? AND IsActive = 1',
        [_deviceId],
      );

      if (result.isEmpty) {
        _logger.w('No active license found for device: $_deviceId');
        return false;
      }

      final licenseData = result.first;
      _deviceLicense = DeviceLicense.fromMap(licenseData);

      // Validate license
      final validation = _deviceLicense!.validate();
      if (!validation.isValid) {
        _logger.w('License validation failed: ${validation.errorMessage}');
        return false;
      }

      // Update license validation count
      _deviceLicense = _deviceLicense!.markValidated();
      await _updateLicenseInDatabase();

      // Cache license
      await _saveCachedLicense();

      _logger.i('Device license verified successfully');
      return true;

    } catch (e, stackTrace) {
      _logger.e('License verification error', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Gets offline authentication capability
  Future<bool> canAuthenticateOffline(String username) async {
    try {
      final storedCredentials = await _loadStoredCredentials(username);
      return storedCredentials != null;
    } catch (e) {
      _logger.e('Error checking offline auth capability: $e');
      return false;
    }
  }

  /// Performs offline authentication
  Future<AuthResult> authenticateOffline(AuthCredentials credentials) async {
    try {
      _logger.i('Offline authentication attempt for user: ${credentials.username}');

      // Load stored credentials
      final storedCredentials = await _loadStoredCredentials(credentials.username);
      if (storedCredentials == null) {
        return AuthResult.failure(error: 'No offline credentials available');
      }

      // Verify password
      final isValid = SecurityUtils.verifyPassword(
        credentials.password,
        storedCredentials.passwordHash,
        storedCredentials.salt,
      );

      if (!isValid) {
        _recordFailedLogin(credentials.username);
        return AuthResult.failure(error: 'Invalid credentials');
      }

      // Load cached license
      await _loadCachedLicense();
      if (_deviceLicense == null) {
        return AuthResult.failure(error: 'Device license not available for offline authentication');
      }

      // Create offline user (limited data)
      final user = User(
        userId: 'offline_${credentials.username}',
        username: credentials.username,
        role: UserRole.viewer, // Restricted role for offline
        isActive: true,
        lastLoginDate: DateTime.now(),
      );

      // Create offline session
      final session = AuthSession(
        sessionId: _uuid.v4(),
        user: user,
        deviceLicense: _deviceLicense!,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(hours: 4)), // Shorter duration
        accessToken: SecurityUtils.generateToken(),
        sessionType: SessionType.temporary,
        metadata: {'offlineMode': true},
      );

      _currentSession = session;
      _sessionController.add(_currentSession);
      _resetSessionTimer();

      await _saveCachedSession();

      _logger.i('Offline authentication successful');
      
      return AuthResult.success(session: session, user: user, metadata: {
        'offlineMode': true,
        'limitedFeatures': true,
      });

    } catch (e, stackTrace) {
      _logger.e('Offline authentication error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Offline authentication failed');
    }
  }

  /// Disposes of the auth service
  Future<void> dispose() async {
    try {
      _sessionTimer?.cancel();
      _inactivityTimer?.cancel();
      await _sessionController.close();
      
      _logger.i('AuthService disposed');
    } catch (e) {
      _logger.e('Error disposing AuthService: $e');
    }
  }

  // Private methods

  Future<void> _initializeDeviceId() async {
    try {
      // Try to load cached device ID
      _deviceId = await _secureStorage.read(key: _deviceIdKey);
      
      if (_deviceId == null || _deviceId!.isEmpty) {
        // Generate new device fingerprint
        _deviceId = await SecurityUtils.generateDeviceFingerprint();
        await _secureStorage.write(key: _deviceIdKey, value: _deviceId!);
        _logger.i('Generated new device ID');
      } else {
        _logger.i('Loaded cached device ID');
      }
    } catch (e) {
      _logger.e('Error initializing device ID: $e');
      _deviceId = SecurityUtils.generateToken(16); // Fallback
    }
  }

  Future<AuthResult> _authenticateUser(AuthCredentials credentials, {bool useStoredHash = false}) async {
    try {
      User? user;
      
      if (useStoredHash) {
        // For biometric authentication, load from stored credentials
        final storedCredentials = await _loadStoredCredentials(credentials.username);
        if (storedCredentials == null) {
          return AuthResult.failure(error: 'No stored credentials found');
        }

        user = User(
          userId: 'stored_${credentials.username}',
          username: credentials.username,
          role: UserRole.cashier, // Default role for biometric
          isActive: true,
          lastLoginDate: DateTime.now(),
        );
      } else {
        // Query user from database
        final result = await _databaseService.query(
          'SELECT * FROM Users WHERE Username = ? AND IsActive = 1',
          [credentials.username],
        );

        if (result.isEmpty) {
          _recordFailedLogin(credentials.username);
          return AuthResult.failure(error: 'User not found');
        }

        user = User.fromMap(result.first);

        // Verify password hash
        final storedHash = result.first['PasswordHash']?.toString();
        if (storedHash == null) {
          return AuthResult.failure(error: 'Invalid user data');
        }

        // For database authentication, we need to implement password verification
        // This is a simplified version - in production, use proper hash comparison
        final salt = SecurityUtils.generateSalt(); // This should be stored with the user
        final isValid = SecurityUtils.verifyPassword(credentials.password, storedHash, salt);
        
        if (!isValid) {
          _recordFailedLogin(credentials.username);
          return AuthResult.failure(error: 'Invalid password');
        }
      }

      // Verify device license
      if (!(await verifyDeviceLicense())) {
        return AuthResult.failure(error: 'Device license verification failed');
      }

      // Create session
      final session = AuthSession(
        sessionId: _uuid.v4(),
        user: user,
        deviceLicense: _deviceLicense!,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(SessionType.standard.defaultDuration),
        accessToken: SecurityUtils.generateJWT({
          'userId': user.userId,
          'username': user.username,
          'deviceId': _deviceId,
          'exp': DateTime.now().add(SessionType.standard.defaultDuration).millisecondsSinceEpoch ~/ 1000,
        }, _deviceId!),
        refreshToken: SecurityUtils.generateToken(),
        sessionType: credentials.biometricEnabled ? SessionType.biometric : SessionType.standard,
      );

      _currentSession = session;
      _sessionController.add(_currentSession);

      // Save session and credentials if requested
      await _saveCachedSession();
      if (credentials.rememberMe) {
        await _saveCredentials(credentials);
      }

      // Reset session timer
      _resetSessionTimer();

      // Clear failed login attempts
      _loginAttempts.remove(credentials.username);

      // Log successful login
      await _logSecurityEvent('LOGIN_SUCCESS', {
        'userId': user.userId,
        'username': user.username,
        'deviceId': _deviceId,
        'sessionType': session.sessionType.name,
        'biometric': credentials.biometricEnabled,
      });

      _logger.i('Authentication successful for user: ${user.username}');
      
      return AuthResult.success(session: session, user: user);

    } catch (e, stackTrace) {
      _logger.e('Authentication error', error: e, stackTrace: stackTrace);
      return AuthResult.failure(error: 'Authentication failed: ${e.toString()}');
    }
  }

  Future<bool> _authenticateWithBiometrics() async {
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Authenticate to access your POS account',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (e) {
      _logger.e('Biometric authentication error: $e');
      return false;
    }
  }

  bool _checkRateLimit(String username) {
    final attempts = _loginAttempts[username] ?? 0;
    return attempts < _maxLoginAttempts;
  }

  void _recordFailedLogin(String username) {
    _loginAttempts[username] = (_loginAttempts[username] ?? 0) + 1;
    
    // Log security event
    _logSecurityEvent('LOGIN_FAILED', {
      'username': username,
      'attempts': _loginAttempts[username],
      'deviceId': _deviceId,
    });

    // Set timer to clear attempts after lockout duration
    Timer(_lockoutDuration, () {
      _loginAttempts.remove(username);
    });
  }

  void _resetSessionTimer() {
    _sessionTimer?.cancel();
    _inactivityTimer?.cancel();

    if (_currentSession != null) {
      final timeUntilExpiry = _currentSession!.timeUntilExpiry;
      if (timeUntilExpiry.isNegative) return;

      _sessionTimer = Timer(timeUntilExpiry, () {
        _logger.i('Session expired for user: ${_currentSession?.user.username}');
        logout();
      });

      // Inactivity timer
      final inactivityTimeout = _currentSession!.sessionType.maxInactivity;
      _inactivityTimer = Timer(inactivityTimeout, () {
        _logger.i('Session expired due to inactivity');
        logout();
      });
    }
  }

  // Cache management methods

  Future<void> _loadCachedSession() async {
    try {
      final sessionData = await _secureStorage.read(key: _sessionKey);
      if (sessionData != null) {
        final sessionMap = jsonDecode(sessionData) as Map<String, dynamic>;
        _currentSession = AuthSession.fromMap(sessionMap);
        
        if (_currentSession!.isValid) {
          _sessionController.add(_currentSession);
          _resetSessionTimer();
          _logger.d('Cached session loaded successfully');
        } else {
          await _clearSessionCache();
          _logger.d('Cached session was invalid, cleared');
        }
      }
    } catch (e) {
      _logger.e('Error loading cached session: $e');
      await _clearSessionCache();
    }
  }

  Future<void> _saveCachedSession() async {
    try {
      if (_currentSession != null) {
        final sessionData = jsonEncode(_currentSession!.toMap(includeTokens: true));
        await _secureStorage.write(key: _sessionKey, value: sessionData);
      }
    } catch (e) {
      _logger.e('Error saving cached session: $e');
    }
  }

  Future<void> _clearSessionCache() async {
    try {
      await _secureStorage.delete(key: _sessionKey);
    } catch (e) {
      _logger.e('Error clearing session cache: $e');
    }
  }

  Future<void> _saveCredentials(AuthCredentials credentials) async {
    try {
      final salt = SecurityUtils.generateSalt();
      final hash = SecurityUtils.hashPassword(credentials.password, salt);
      
      final storedCredentials = StoredCredentials(
        username: credentials.username,
        passwordHash: hash,
        salt: salt,
        lastLoginDate: DateTime.now(),
        biometricEnabled: credentials.biometricEnabled,
        deviceId: _deviceId,
      );

      final credentialsData = jsonEncode(storedCredentials.toMap());
      await _secureStorage.write(
        key: '${_credentialsKey}_${credentials.username}',
        value: credentialsData,
      );
    } catch (e) {
      _logger.e('Error saving credentials: $e');
    }
  }

  Future<StoredCredentials?> _loadStoredCredentials(String username) async {
    try {
      final credentialsData = await _secureStorage.read(key: '${_credentialsKey}_$username');
      if (credentialsData != null) {
        final credentialsMap = jsonDecode(credentialsData) as Map<String, dynamic>;
        return StoredCredentials.fromMap(credentialsMap);
      }
    } catch (e) {
      _logger.e('Error loading stored credentials: $e');
    }
    return null;
  }

  Future<void> _clearStoredCredentials(String username) async {
    try {
      await _secureStorage.delete(key: '${_credentialsKey}_$username');
    } catch (e) {
      _logger.e('Error clearing stored credentials: $e');
    }
  }

  Future<void> _loadDeviceLicense() async {
    try {
      final licenseData = await _secureStorage.read(key: _licenseKey);
      if (licenseData != null) {
        final licenseMap = jsonDecode(licenseData) as Map<String, dynamic>;
        _deviceLicense = DeviceLicense.fromMap(licenseMap);
        _logger.d('Cached device license loaded');
      }
    } catch (e) {
      _logger.e('Error loading cached license: $e');
    }
  }

  Future<void> _saveCachedLicense() async {
    try {
      if (_deviceLicense != null) {
        final licenseData = jsonEncode(_deviceLicense!.toMap());
        await _secureStorage.write(key: _licenseKey, value: licenseData);
      }
    } catch (e) {
      _logger.e('Error saving cached license: $e');
    }
  }

  Future<void> _updateLicenseInDatabase() async {
    try {
      if (_deviceLicense != null) {
        await _databaseService.update(
          'DeviceLicenses',
          {
            'LastValidationDate': _deviceLicense!.lastValidationDate?.toIso8601String(),
            'ValidationCount': _deviceLicense!.validationCount,
          },
          where: 'DeviceID = ?',
          whereArgs: [_deviceLicense!.deviceId],
        );
      }
    } catch (e) {
      _logger.e('Error updating license in database: $e');
    }
  }

  Future<bool> _isBiometricEnabled(String username) async {
    try {
      final enabled = await _secureStorage.read(key: '${_biometricKey}_$username');
      return enabled == 'true';
    } catch (e) {
      _logger.e('Error checking biometric status: $e');
      return false;
    }
  }

  Future<void> _setBiometricEnabled(String username, bool enabled) async {
    try {
      await _secureStorage.write(
        key: '${_biometricKey}_$username',
        value: enabled.toString(),
      );
    } catch (e) {
      _logger.e('Error setting biometric status: $e');
    }
  }

  Future<void> _logSecurityEvent(String eventType, Map<String, dynamic> details) async {
    try {
      final event = {
        'eventType': eventType,
        'timestamp': DateTime.now().toIso8601String(),
        'deviceId': _deviceId,
        ...details,
      };

      // In a real implementation, send to security audit log
      _logger.i('Security Event: $eventType - ${jsonEncode(details)}');

      // Could also store in local database for offline audit
    } catch (e) {
      _logger.e('Error logging security event: $e');
    }
  }
}