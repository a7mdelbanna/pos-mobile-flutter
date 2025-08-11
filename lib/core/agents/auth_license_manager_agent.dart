import 'dart:async';
import 'dart:convert';
import 'package:logger/logger.dart';

import '../interfaces/i_health_check.dart';
import '../services/message_bus.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../utils/security_utils.dart';
import '../../data/models/user.dart';
import '../../data/models/auth_credentials.dart';
import '../../data/models/device_license.dart';
import '../../data/models/auth_session.dart';
import 'base_agent.dart';
import 'agent_state.dart';

/// Configuration for the Auth & License Manager Agent
class AuthLicenseConfig {
  const AuthLicenseConfig({
    this.sessionCheckInterval = const Duration(minutes: 5),
    this.licenseCheckInterval = const Duration(hours: 4),
    this.autoLogoutTimeout = const Duration(minutes: 30),
    this.enableAuditLogging = true,
    this.enableBiometrics = true,
    this.maxConcurrentSessions = 1,
    this.offlineModeEnabled = true,
  });

  final Duration sessionCheckInterval;
  final Duration licenseCheckInterval;
  final Duration autoLogoutTimeout;
  final bool enableAuditLogging;
  final bool enableBiometrics;
  final int maxConcurrentSessions;
  final bool offlineModeEnabled;
}

/// Authentication and License Manager Agent
/// Handles user authentication, session management, device licensing, and security auditing
class AuthLicenseManagerAgent extends BaseAgent {
  AuthLicenseManagerAgent({
    required DatabaseService databaseService,
    required MessageBus messageBus,
    AuthLicenseConfig? config,
    Logger? logger,
  }) : _databaseService = databaseService,
       _config = config ?? const AuthLicenseConfig(),
       super(
         agentName: 'Auth & License Manager',
         agentType: 'security',
         priority: AgentPriority.critical,
         dependencies: ['DatabaseService'],
         messageBus: messageBus,
         logger: logger,
       ) {
    _authService = AuthService(
      databaseService: _databaseService,
      logger: _logger,
    );
  }

  final DatabaseService _databaseService;
  final AuthLicenseConfig _config;
  late final AuthService _authService;

  // Timers for periodic tasks
  Timer? _sessionCheckTimer;
  Timer? _licenseCheckTimer;
  Timer? _autoLogoutTimer;

  // Session management
  final Map<String, AuthSession> _activeSessions = {};
  StreamSubscription? _sessionStreamSubscription;

  // Security audit
  final List<Map<String, dynamic>> _auditLog = [];
  static const int _maxAuditLogSize = 1000;

  // Health monitoring
  DateTime? _lastHealthCheck;
  int _healthCheckCount = 0;
  int _authenticationAttempts = 0;
  int _successfulAuthentications = 0;
  int _failedAuthentications = 0;

  @override
  List<String> get subscribedTopics => [
    'auth.login',
    'auth.logout',
    'auth.refresh',
    'auth.validate',
    'auth.biometric.enable',
    'auth.biometric.disable',
    'license.verify',
    'license.status',
    'session.extend',
    'security.audit',
    'user.permissions.check',
  ];

  @override
  Future<void> onInitialize() async {
    try {
      logActivity('Initializing Auth & License Manager Agent');

      // Initialize auth service
      await _initializeAuthService();

      // Set up session monitoring
      await _setupSessionMonitoring();

      // Verify device license
      await _verifyDeviceLicense();

      // Set up periodic tasks
      await _startPeriodicTasks();

      logActivity('Auth & License Manager Agent initialized successfully');

    } catch (e, stackTrace) {
      logActivity('Failed to initialize: $e', level: Level.error);
      rethrow;
    }
  }

  @override
  Future<void> onStart() async {
    try {
      logActivity('Starting Auth & License Manager Agent');

      // Start monitoring active sessions
      await _startSessionMonitoring();

      // Perform initial health check
      await _performInitialHealthCheck();

      logActivity('Auth & License Manager Agent started successfully');

    } catch (e, stackTrace) {
      logActivity('Failed to start: $e', level: Level.error);
      rethrow;
    }
  }

  @override
  Future<void> onStop() async {
    try {
      logActivity('Stopping Auth & License Manager Agent');

      // Stop all timers
      _sessionCheckTimer?.cancel();
      _licenseCheckTimer?.cancel();
      _autoLogoutTimer?.cancel();

      // Cancel session monitoring
      await _sessionStreamSubscription?.cancel();

      // Logout all active sessions
      await _logoutAllSessions();

      logActivity('Auth & License Manager Agent stopped successfully');

    } catch (e, stackTrace) {
      logActivity('Error during stop: $e', level: Level.error);
    }
  }

  @override
  Future<void> onDispose() async {
    try {
      logActivity('Disposing Auth & License Manager Agent');

      // Dispose auth service
      await _authService.dispose();

      logActivity('Auth & License Manager Agent disposed successfully');

    } catch (e, stackTrace) {
      logActivity('Error during disposal: $e', level: Level.error);
    }
  }

  @override
  Future<Map<String, dynamic>?> onHandleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  ) async {
    try {
      logActivity('Handling message: $messageType');

      switch (messageType) {
        case 'auth.login':
          return await _handleLogin(data);
        
        case 'auth.logout':
          return await _handleLogout(data);
        
        case 'auth.refresh':
          return await _handleRefresh(data);
        
        case 'auth.validate':
          return await _handleValidate(data);
        
        case 'auth.biometric.enable':
          return await _handleEnableBiometric(data);
        
        case 'auth.biometric.disable':
          return await _handleDisableBiometric(data);
        
        case 'license.verify':
          return await _handleLicenseVerify(data);
        
        case 'license.status':
          return await _handleLicenseStatus(data);
        
        case 'session.extend':
          return await _handleSessionExtend(data);
        
        case 'security.audit':
          return await _handleSecurityAudit(data);
        
        case 'user.permissions.check':
          return await _handlePermissionsCheck(data);
        
        default:
          return {'error': 'Unknown message type: $messageType'};
      }

    } catch (e, stackTrace) {
      logActivity('Error handling message $messageType: $e', level: Level.error);
      return {
        'error': 'Failed to process message',
        'details': e.toString(),
      };
    }
  }

  @override
  Future<HealthResult> onPerformHealthCheck() async {
    final startTime = DateTime.now();
    final issues = <String>[];
    final recommendations = <String>[];
    double score = 1.0;

    try {
      _lastHealthCheck = DateTime.now();
      _healthCheckCount++;

      // Check auth service health
      if (!_authService.isAuthenticated && _activeSessions.isNotEmpty) {
        issues.add('Auth service state inconsistent with active sessions');
        score -= 0.2;
      }

      // Check session validity
      final invalidSessions = <String>[];
      for (final entry in _activeSessions.entries) {
        if (!await _authService.validateSession()) {
          invalidSessions.add(entry.key);
        }
      }

      if (invalidSessions.isNotEmpty) {
        issues.add('${invalidSessions.length} invalid sessions detected');
        score -= 0.1 * invalidSessions.length;
        recommendations.add('Clean up invalid sessions');
      }

      // Check license status
      final licenseValid = await _authService.verifyDeviceLicense();
      if (!licenseValid) {
        issues.add('Device license validation failed');
        score -= 0.3;
        recommendations.add('Renew or reactivate device license');
      }

      // Check database connectivity
      try {
        await _databaseService.query('SELECT 1', []);
      } catch (e) {
        issues.add('Database connectivity issues');
        score -= 0.4;
        recommendations.add('Check database connection');
      }

      // Check authentication success rate
      if (_authenticationAttempts > 0) {
        final successRate = _successfulAuthentications / _authenticationAttempts;
        if (successRate < 0.5) {
          issues.add('Low authentication success rate: ${(successRate * 100).toStringAsFixed(1)}%');
          score -= 0.2;
          recommendations.add('Review authentication issues');
        }
      }

      // Determine health status
      final responseTime = DateTime.now().difference(startTime);
      
      if (score >= 0.8) {
        return HealthResult.healthy(
          responseTime: responseTime,
          details: {
            'score': score,
            'activeSessions': _activeSessions.length,
            'authAttempts': _authenticationAttempts,
            'successRate': _authenticationAttempts > 0 
                ? _successfulAuthentications / _authenticationAttempts 
                : 0.0,
          },
        );
      } else if (score >= 0.5) {
        return HealthResult.degraded(
          responseTime: responseTime,
          reason: issues.join(', '),
          recommendations: recommendations,
          details: {
            'score': score,
            'issues': issues,
            'activeSessions': _activeSessions.length,
          },
        );
      } else {
        return HealthResult.unhealthy(
          responseTime: responseTime,
          reason: issues.join(', '),
          recommendations: recommendations,
          details: {
            'score': score,
            'criticalIssues': issues,
            'activeSessions': _activeSessions.length,
          },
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

  // Message handlers

  Future<Map<String, dynamic>> _handleLogin(Map<String, dynamic> data) async {
    try {
      _authenticationAttempts++;

      final credentials = AuthCredentials.fromMap(data);
      final result = await _authService.login(credentials);

      if (result.success) {
        _successfulAuthentications++;
        _activeSessions[result.session!.sessionId] = result.session!;
        
        await _logAuditEvent('USER_LOGIN', {
          'userId': result.session!.user.userId,
          'username': result.session!.user.username,
          'sessionId': result.session!.sessionId,
          'sessionType': result.session!.sessionType.name,
          'deviceId': _authService.deviceId,
        });

        // Send authentication success event
        await sendMessage(
          topic: 'system.auth.success',
          data: {
            'userId': result.session!.user.userId,
            'username': result.session!.user.username,
            'sessionId': result.session!.sessionId,
          },
        );

        return {
          'success': true,
          'session': result.session!.toJson(),
          'user': result.user!.toJson(),
          'requiresBiometricSetup': result.requiresBiometricSetup,
        };
      } else {
        _failedAuthentications++;
        
        await _logAuditEvent('USER_LOGIN_FAILED', {
          'username': credentials.username,
          'error': result.error,
          'deviceId': _authService.deviceId,
        });

        return {
          'success': false,
          'error': result.error,
        };
      }

    } catch (e) {
      _failedAuthentications++;
      return {
        'success': false,
        'error': 'Login failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleLogout(Map<String, dynamic> data) async {
    try {
      final sessionId = data['sessionId'] as String?;
      
      if (sessionId != null) {
        // Logout specific session
        final session = _activeSessions.remove(sessionId);
        if (session != null) {
          await _logAuditEvent('USER_LOGOUT', {
            'userId': session.user.userId,
            'username': session.user.username,
            'sessionId': sessionId,
            'deviceId': _authService.deviceId,
          });
        }
      } else {
        // Logout current session
        await _authService.logout();
        _activeSessions.clear();
      }

      return {'success': true};

    } catch (e) {
      return {
        'success': false,
        'error': 'Logout failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleRefresh(Map<String, dynamic> data) async {
    try {
      final result = await _authService.refreshSession();

      if (result.success) {
        _activeSessions[result.session!.sessionId] = result.session!;
        
        return {
          'success': true,
          'session': result.session!.toJson(),
        };
      } else {
        return {
          'success': false,
          'error': result.error,
        };
      }

    } catch (e) {
      return {
        'success': false,
        'error': 'Session refresh failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleValidate(Map<String, dynamic> data) async {
    try {
      final isValid = await _authService.validateSession();
      final currentSession = _authService.currentSession;

      return {
        'valid': isValid,
        'session': currentSession?.toJson(),
        'user': currentSession?.user.toJson(),
      };

    } catch (e) {
      return {
        'valid': false,
        'error': 'Validation failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleEnableBiometric(Map<String, dynamic> data) async {
    try {
      if (!_config.enableBiometrics) {
        return {
          'success': false,
          'error': 'Biometric authentication is disabled',
        };
      }

      final result = await _authService.enableBiometricAuth();

      if (result.success) {
        await _logAuditEvent('BIOMETRIC_ENABLED', {
          'userId': _authService.currentUser?.userId,
          'username': _authService.currentUser?.username,
          'deviceId': _authService.deviceId,
        });
      }

      return {
        'success': result.success,
        'error': result.error,
        'metadata': result.metadata,
      };

    } catch (e) {
      return {
        'success': false,
        'error': 'Enable biometric failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleDisableBiometric(Map<String, dynamic> data) async {
    try {
      await _authService.disableBiometricAuth();

      await _logAuditEvent('BIOMETRIC_DISABLED', {
        'userId': _authService.currentUser?.userId,
        'username': _authService.currentUser?.username,
        'deviceId': _authService.deviceId,
      });

      return {'success': true};

    } catch (e) {
      return {
        'success': false,
        'error': 'Disable biometric failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleLicenseVerify(Map<String, dynamic> data) async {
    try {
      final isValid = await _authService.verifyDeviceLicense();
      final license = _authService.deviceLicense;

      await _logAuditEvent('LICENSE_VERIFICATION', {
        'deviceId': _authService.deviceId,
        'licenseKey': license?.licenseKey,
        'isValid': isValid,
        'expiryDate': license?.expiryDate.toIso8601String(),
      });

      return {
        'valid': isValid,
        'license': license?.toJson(),
      };

    } catch (e) {
      return {
        'valid': false,
        'error': 'License verification failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleLicenseStatus(Map<String, dynamic> data) async {
    try {
      final license = _authService.deviceLicense;
      
      if (license == null) {
        return {
          'status': 'not_found',
          'error': 'No license found for this device',
        };
      }

      final validation = license.validate();

      return {
        'status': validation.status.name,
        'valid': validation.isValid,
        'license': license.toJson(),
        'daysUntilExpiry': validation.daysUntilExpiry,
        'warnings': validation.warnings,
        'errors': validation.errors,
      };

    } catch (e) {
      return {
        'status': 'error',
        'error': 'Failed to get license status: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleSessionExtend(Map<String, dynamic> data) async {
    try {
      final sessionId = data['sessionId'] as String?;
      final extensionMinutes = data['extensionMinutes'] as int? ?? 30;
      final extension = Duration(minutes: extensionMinutes);

      if (sessionId == null || !_activeSessions.containsKey(sessionId)) {
        return {
          'success': false,
          'error': 'Session not found',
        };
      }

      final session = _activeSessions[sessionId]!;
      final extendedSession = session.extend(extension);
      _activeSessions[sessionId] = extendedSession;

      await _logAuditEvent('SESSION_EXTENDED', {
        'sessionId': sessionId,
        'userId': session.user.userId,
        'extensionMinutes': extensionMinutes,
        'newExpiryTime': extendedSession.expiresAt.toIso8601String(),
      });

      return {
        'success': true,
        'session': extendedSession.toJson(),
      };

    } catch (e) {
      return {
        'success': false,
        'error': 'Session extension failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handleSecurityAudit(Map<String, dynamic> data) async {
    try {
      final limit = data['limit'] as int? ?? 100;
      final startTime = data['startTime'] as String?;
      final endTime = data['endTime'] as String?;
      final eventType = data['eventType'] as String?;

      var auditEntries = List<Map<String, dynamic>>.from(_auditLog);

      // Filter by date range
      if (startTime != null) {
        final start = DateTime.parse(startTime);
        auditEntries = auditEntries.where((entry) {
          final timestamp = DateTime.parse(entry['timestamp']);
          return timestamp.isAfter(start);
        }).toList();
      }

      if (endTime != null) {
        final end = DateTime.parse(endTime);
        auditEntries = auditEntries.where((entry) {
          final timestamp = DateTime.parse(entry['timestamp']);
          return timestamp.isBefore(end);
        }).toList();
      }

      // Filter by event type
      if (eventType != null) {
        auditEntries = auditEntries.where((entry) {
          return entry['eventType'] == eventType;
        }).toList();
      }

      // Limit results
      if (auditEntries.length > limit) {
        auditEntries = auditEntries.sublist(auditEntries.length - limit);
      }

      return {
        'success': true,
        'entries': auditEntries,
        'count': auditEntries.length,
        'totalEntries': _auditLog.length,
      };

    } catch (e) {
      return {
        'success': false,
        'error': 'Security audit failed: ${e.toString()}',
      };
    }
  }

  Future<Map<String, dynamic>> _handlePermissionsCheck(Map<String, dynamic> data) async {
    try {
      final currentUser = _authService.currentUser;
      if (currentUser == null) {
        return {
          'success': false,
          'error': 'No authenticated user',
        };
      }

      final permission = data['permission'] as String;
      final hasPermission = currentUser.hasPermission(permission);

      return {
        'success': true,
        'hasPermission': hasPermission,
        'user': currentUser.toJson(),
      };

    } catch (e) {
      return {
        'success': false,
        'error': 'Permission check failed: ${e.toString()}',
      };
    }
  }

  // Private methods

  Future<void> _initializeAuthService() async {
    // Auth service initializes itself in constructor
    logActivity('Auth service initialized');
  }

  Future<void> _setupSessionMonitoring() async {
    _sessionStreamSubscription = _authService.sessionStream.listen(
      (session) {
        if (session != null) {
          _activeSessions[session.sessionId] = session;
        } else {
          _activeSessions.clear();
        }
      },
      onError: (error) {
        logActivity('Session stream error: $error', level: Level.error);
      },
    );
  }

  Future<void> _verifyDeviceLicense() async {
    final isValid = await _authService.verifyDeviceLicense();
    if (!isValid) {
      logActivity('Device license verification failed', level: Level.warning);
    } else {
      logActivity('Device license verified successfully');
    }
  }

  Future<void> _startPeriodicTasks() async {
    // Session check timer
    _sessionCheckTimer = Timer.periodic(_config.sessionCheckInterval, (_) {
      _checkActiveSessions();
    });

    // License check timer
    _licenseCheckTimer = Timer.periodic(_config.licenseCheckInterval, (_) {
      _verifyDeviceLicense();
    });

    // Auto-logout timer
    if (_config.autoLogoutTimeout.inMinutes > 0) {
      _autoLogoutTimer = Timer.periodic(_config.autoLogoutTimeout, (_) {
        _checkAutoLogout();
      });
    }
  }

  Future<void> _startSessionMonitoring() async {
    // Additional session monitoring logic can be added here
    logActivity('Session monitoring started');
  }

  Future<void> _performInitialHealthCheck() async {
    try {
      await onPerformHealthCheck();
      logActivity('Initial health check completed');
    } catch (e) {
      logActivity('Initial health check failed: $e', level: Level.error);
    }
  }

  Future<void> _logoutAllSessions() async {
    try {
      for (final sessionId in _activeSessions.keys) {
        await _logAuditEvent('SESSION_TERMINATED', {
          'sessionId': sessionId,
          'reason': 'Agent shutdown',
        });
      }

      await _authService.logout();
      _activeSessions.clear();

      logActivity('All sessions logged out');
    } catch (e) {
      logActivity('Error logging out sessions: $e', level: Level.error);
    }
  }

  Future<void> _checkActiveSessions() async {
    try {
      final expiredSessions = <String>[];

      for (final entry in _activeSessions.entries) {
        if (entry.value.isExpired || !entry.value.isValid) {
          expiredSessions.add(entry.key);
        }
      }

      for (final sessionId in expiredSessions) {
        final session = _activeSessions.remove(sessionId);
        if (session != null) {
          await _logAuditEvent('SESSION_EXPIRED', {
            'sessionId': sessionId,
            'userId': session.user.userId,
            'username': session.user.username,
          });
        }
      }

      if (expiredSessions.isNotEmpty) {
        logActivity('Cleaned up ${expiredSessions.length} expired sessions');
      }

    } catch (e) {
      logActivity('Error checking active sessions: $e', level: Level.error);
    }
  }

  Future<void> _checkAutoLogout() async {
    try {
      final currentSession = _authService.currentSession;
      if (currentSession == null) return;

      final lastActivity = currentSession.lastActivity;
      if (lastActivity != null) {
        final inactivityDuration = DateTime.now().difference(lastActivity);
        if (inactivityDuration >= _config.autoLogoutTimeout) {
          await _authService.logout();
          
          await _logAuditEvent('AUTO_LOGOUT', {
            'sessionId': currentSession.sessionId,
            'userId': currentSession.user.userId,
            'inactivityDuration': inactivityDuration.inMinutes,
          });

          logActivity('User auto-logged out due to inactivity');
        }
      }

    } catch (e) {
      logActivity('Error during auto-logout check: $e', level: Level.error);
    }
  }

  Future<void> _logAuditEvent(String eventType, Map<String, dynamic> details) async {
    if (!_config.enableAuditLogging) return;

    try {
      final auditEntry = {
        'eventType': eventType,
        'timestamp': DateTime.now().toIso8601String(),
        'agentId': agentId,
        'details': details,
      };

      _auditLog.add(auditEntry);

      // Maintain audit log size
      if (_auditLog.length > _maxAuditLogSize) {
        _auditLog.removeRange(0, _auditLog.length - _maxAuditLogSize);
      }

      // Send audit event to message bus
      await sendMessage(
        topic: 'system.security.audit',
        data: auditEntry,
        type: MessageType.event,
        priority: MessagePriority.high,
      );

    } catch (e) {
      logActivity('Error logging audit event: $e', level: Level.error);
    }
  }
}