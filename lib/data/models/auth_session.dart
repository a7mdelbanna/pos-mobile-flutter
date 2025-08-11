import 'package:equatable/equatable.dart';
import 'user.dart';
import 'device_license.dart';

/// Represents an active authentication session
class AuthSession extends Equatable {
  const AuthSession({
    required this.sessionId,
    required this.user,
    required this.deviceLicense,
    required this.createdAt,
    required this.expiresAt,
    required this.accessToken,
    this.refreshToken,
    this.lastActivity,
    this.sessionType = SessionType.standard,
    this.ipAddress,
    this.userAgent,
    this.isActive = true,
    this.metadata = const {},
  });

  /// Unique session identifier
  final String sessionId;

  /// Authenticated user
  final User user;

  /// Device license for this session
  final DeviceLicense deviceLicense;

  /// When the session was created
  final DateTime createdAt;

  /// When the session expires
  final DateTime expiresAt;

  /// Access token for API requests
  final String accessToken;

  /// Refresh token for renewing access
  final String? refreshToken;

  /// Last activity timestamp
  final DateTime? lastActivity;

  /// Type of session
  final SessionType sessionType;

  /// Client IP address
  final String? ipAddress;

  /// Client user agent
  final String? userAgent;

  /// Whether the session is active
  final bool isActive;

  /// Additional session metadata
  final Map<String, dynamic> metadata;

  /// Creates a copy with updated fields
  AuthSession copyWith({
    String? sessionId,
    User? user,
    DeviceLicense? deviceLicense,
    DateTime? createdAt,
    DateTime? expiresAt,
    String? accessToken,
    String? refreshToken,
    DateTime? lastActivity,
    SessionType? sessionType,
    String? ipAddress,
    String? userAgent,
    bool? isActive,
    Map<String, dynamic>? metadata,
  }) {
    return AuthSession(
      sessionId: sessionId ?? this.sessionId,
      user: user ?? this.user,
      deviceLicense: deviceLicense ?? this.deviceLicense,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      lastActivity: lastActivity ?? this.lastActivity,
      sessionType: sessionType ?? this.sessionType,
      ipAddress: ipAddress ?? this.ipAddress,
      userAgent: userAgent ?? this.userAgent,
      isActive: isActive ?? this.isActive,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Creates AuthSession from a map
  factory AuthSession.fromMap(Map<String, dynamic> map) {
    return AuthSession(
      sessionId: map['sessionId']?.toString() ?? '',
      user: User.fromMap(map['user'] ?? {}),
      deviceLicense: DeviceLicense.fromMap(map['deviceLicense'] ?? {}),
      createdAt: DateTime.parse(
        map['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
      ),
      expiresAt: DateTime.parse(
        map['expiresAt']?.toString() ?? DateTime.now().add(const Duration(hours: 8)).toIso8601String(),
      ),
      accessToken: map['accessToken']?.toString() ?? '',
      refreshToken: map['refreshToken']?.toString(),
      lastActivity: map['lastActivity'] != null
          ? DateTime.tryParse(map['lastActivity'].toString())
          : null,
      sessionType: SessionType.fromString(map['sessionType']?.toString()),
      ipAddress: map['ipAddress']?.toString(),
      userAgent: map['userAgent']?.toString(),
      isActive: map['isActive'] == true,
      metadata: map['metadata'] is Map
          ? Map<String, dynamic>.from(map['metadata'])
          : {},
    );
  }

  /// Converts to map
  Map<String, dynamic> toMap({bool includeTokens = true}) {
    final map = <String, dynamic>{
      'sessionId': sessionId,
      'user': user.toMap(),
      'deviceLicense': deviceLicense.toMap(),
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'lastActivity': lastActivity?.toIso8601String(),
      'sessionType': sessionType.name,
      'ipAddress': ipAddress,
      'userAgent': userAgent,
      'isActive': isActive,
      'metadata': metadata,
    };

    if (includeTokens) {
      map['accessToken'] = accessToken;
      map['refreshToken'] = refreshToken;
    }

    return map;
  }

  /// Converts to JSON (excludes sensitive tokens by default)
  Map<String, dynamic> toJson() => toMap(includeTokens: false);

  /// Creates AuthSession from JSON
  factory AuthSession.fromJson(Map<String, dynamic> json) =>
      AuthSession.fromMap(json);

  /// Validates the session
  SessionValidationResult validate() {
    final now = DateTime.now();
    final errors = <String>[];
    final warnings = <String>[];

    // Check if session is active
    if (!isActive) {
      errors.add('Session is deactivated');
    }

    // Check expiry
    if (now.isAfter(expiresAt)) {
      errors.add('Session has expired');
    } else if (now.isAfter(expiresAt.subtract(const Duration(minutes: 30)))) {
      warnings.add('Session will expire soon');
    }

    // Check if user is active
    if (!user.isActive) {
      errors.add('User account is deactivated');
    }

    // Check device license
    final licenseValidation = deviceLicense.validate();
    if (!licenseValidation.isValid) {
      errors.addAll(licenseValidation.errors);
    }
    warnings.addAll(licenseValidation.warnings);

    // Check for session inactivity
    if (lastActivity != null) {
      final inactivityDuration = now.difference(lastActivity!);
      if (inactivityDuration > sessionType.maxInactivity) {
        errors.add('Session expired due to inactivity');
      } else if (inactivityDuration > sessionType.warningInactivity) {
        warnings.add('Session will expire due to inactivity');
      }
    }

    // Check access token
    if (accessToken.isEmpty) {
      errors.add('Invalid access token');
    }

    return SessionValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
      warnings: warnings,
      timeUntilExpiry: expiresAt.difference(now),
      isExpiringSoon: warnings.isNotEmpty,
    );
  }

  /// Checks if the session is currently valid
  bool get isValid {
    final validation = validate();
    return validation.isValid;
  }

  /// Checks if the session is expired
  bool get isExpired {
    return DateTime.now().isAfter(expiresAt) || !isActive;
  }

  /// Gets time until session expires
  Duration get timeUntilExpiry {
    return expiresAt.difference(DateTime.now());
  }

  /// Updates the session activity timestamp
  AuthSession updateActivity() {
    return copyWith(
      lastActivity: DateTime.now(),
      metadata: {
        ...metadata,
        'lastActivityUpdate': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Extends the session expiry time
  AuthSession extend(Duration extension) {
    final newExpiry = expiresAt.add(extension);
    final maxExpiry = createdAt.add(sessionType.maxDuration);
    
    return copyWith(
      expiresAt: newExpiry.isBefore(maxExpiry) ? newExpiry : maxExpiry,
      lastActivity: DateTime.now(),
      metadata: {
        ...metadata,
        'extended': true,
        'extensionTime': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Deactivates the session
  AuthSession deactivate() {
    return copyWith(
      isActive: false,
      metadata: {
        ...metadata,
        'deactivatedAt': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Creates a refreshed session with new tokens
  AuthSession refresh({
    required String newAccessToken,
    String? newRefreshToken,
    Duration? extensionTime,
  }) {
    final extension = extensionTime ?? sessionType.defaultDuration;
    return copyWith(
      accessToken: newAccessToken,
      refreshToken: newRefreshToken ?? refreshToken,
      expiresAt: DateTime.now().add(extension),
      lastActivity: DateTime.now(),
      metadata: {
        ...metadata,
        'refreshedAt': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Gets summary information for logging
  Map<String, dynamic> getSummary() {
    return {
      'sessionId': sessionId,
      'userId': user.userId,
      'username': user.username,
      'deviceId': deviceLicense.deviceId,
      'sessionType': sessionType.name,
      'isActive': isActive,
      'isValid': isValid,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'lastActivity': lastActivity?.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        sessionId,
        user,
        deviceLicense,
        createdAt,
        expiresAt,
        accessToken,
        refreshToken,
        lastActivity,
        sessionType,
        ipAddress,
        userAgent,
        isActive,
        metadata,
      ];

  @override
  String toString() {
    return 'AuthSession(sessionId: $sessionId, userId: ${user.userId}, '
           'deviceId: ${deviceLicense.deviceId}, isActive: $isActive, '
           'isValid: $isValid, expiresAt: $expiresAt)';
  }
}

/// Types of authentication sessions
enum SessionType {
  standard('standard'),
  biometric('biometric'),
  temporary('temporary'),
  service('service');

  const SessionType(this.name);
  final String name;

  /// Creates SessionType from string
  static SessionType fromString(String? type) {
    switch (type?.toLowerCase()) {
      case 'standard':
        return SessionType.standard;
      case 'biometric':
        return SessionType.biometric;
      case 'temporary':
        return SessionType.temporary;
      case 'service':
        return SessionType.service;
      default:
        return SessionType.standard;
    }
  }

  /// Default session duration
  Duration get defaultDuration {
    switch (this) {
      case SessionType.standard:
        return const Duration(hours: 8);
      case SessionType.biometric:
        return const Duration(hours: 24);
      case SessionType.temporary:
        return const Duration(hours: 1);
      case SessionType.service:
        return const Duration(days: 30);
    }
  }

  /// Maximum session duration
  Duration get maxDuration {
    switch (this) {
      case SessionType.standard:
        return const Duration(hours: 24);
      case SessionType.biometric:
        return const Duration(days: 7);
      case SessionType.temporary:
        return const Duration(hours: 4);
      case SessionType.service:
        return const Duration(days: 365);
    }
  }

  /// Maximum inactivity before expiry
  Duration get maxInactivity {
    switch (this) {
      case SessionType.standard:
        return const Duration(minutes: 30);
      case SessionType.biometric:
        return const Duration(hours: 4);
      case SessionType.temporary:
        return const Duration(minutes: 15);
      case SessionType.service:
        return const Duration(days: 7);
    }
  }

  /// Inactivity warning threshold
  Duration get warningInactivity {
    switch (this) {
      case SessionType.standard:
        return const Duration(minutes: 25);
      case SessionType.biometric:
        return const Duration(hours: 3);
      case SessionType.temporary:
        return const Duration(minutes: 10);
      case SessionType.service:
        return const Duration(days: 5);
    }
  }
}

/// Result of session validation
class SessionValidationResult {
  const SessionValidationResult({
    required this.isValid,
    required this.errors,
    required this.warnings,
    required this.timeUntilExpiry,
    required this.isExpiringSoon,
  });

  /// Whether the session is valid
  final bool isValid;

  /// List of validation errors
  final List<String> errors;

  /// List of validation warnings
  final List<String> warnings;

  /// Time until session expires
  final Duration timeUntilExpiry;

  /// Whether the session is expiring soon
  final bool isExpiringSoon;

  /// Gets the first error message
  String? get firstError => errors.isNotEmpty ? errors.first : null;

  /// Gets all errors as a single message
  String get errorMessage => errors.join('. ');

  /// Gets the first warning message
  String? get firstWarning => warnings.isNotEmpty ? warnings.first : null;

  /// Gets all warnings as a single message
  String get warningMessage => warnings.join('. ');
}