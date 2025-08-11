import 'package:equatable/equatable.dart';

/// Authentication credentials for login
class AuthCredentials extends Equatable {
  const AuthCredentials({
    required this.username,
    required this.password,
    this.rememberMe = false,
    this.biometricEnabled = false,
    this.deviceId,
    this.metadata = const {},
  });

  /// Username for authentication
  final String username;

  /// Password for authentication (plain text, will be hashed)
  final String password;

  /// Whether to remember the user for future logins
  final bool rememberMe;

  /// Whether biometric authentication is enabled
  final bool biometricEnabled;

  /// Unique device identifier
  final String? deviceId;

  /// Additional authentication metadata
  final Map<String, dynamic> metadata;

  /// Creates a copy with updated fields
  AuthCredentials copyWith({
    String? username,
    String? password,
    bool? rememberMe,
    bool? biometricEnabled,
    String? deviceId,
    Map<String, dynamic>? metadata,
  }) {
    return AuthCredentials(
      username: username ?? this.username,
      password: password ?? this.password,
      rememberMe: rememberMe ?? this.rememberMe,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      deviceId: deviceId ?? this.deviceId,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Creates AuthCredentials from a map
  factory AuthCredentials.fromMap(Map<String, dynamic> map) {
    return AuthCredentials(
      username: map['username']?.toString() ?? '',
      password: map['password']?.toString() ?? '',
      rememberMe: map['rememberMe'] == true,
      biometricEnabled: map['biometricEnabled'] == true,
      deviceId: map['deviceId']?.toString(),
      metadata: map['metadata'] is Map
          ? Map<String, dynamic>.from(map['metadata'])
          : {},
    );
  }

  /// Converts to map (excluding sensitive data by default)
  Map<String, dynamic> toMap({bool includeSensitive = false}) {
    final map = <String, dynamic>{
      'username': username,
      'rememberMe': rememberMe,
      'biometricEnabled': biometricEnabled,
      'deviceId': deviceId,
      'metadata': metadata,
    };

    if (includeSensitive) {
      map['password'] = password;
    }

    return map;
  }

  /// Converts to JSON (safe for serialization)
  Map<String, dynamic> toJson() => toMap(includeSensitive: false);

  /// Creates AuthCredentials from JSON
  factory AuthCredentials.fromJson(Map<String, dynamic> json) =>
      AuthCredentials.fromMap(json);

  /// Creates credentials for biometric authentication
  factory AuthCredentials.biometric({
    required String username,
    required String deviceId,
    Map<String, dynamic> metadata = const {},
  }) {
    return AuthCredentials(
      username: username,
      password: '', // No password needed for biometric
      rememberMe: true,
      biometricEnabled: true,
      deviceId: deviceId,
      metadata: metadata,
    );
  }

  /// Validates the credentials
  AuthValidationResult validate() {
    final errors = <String>[];

    // Username validation
    if (username.isEmpty) {
      errors.add('Username is required');
    } else if (username.length < 3) {
      errors.add('Username must be at least 3 characters');
    } else if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(username)) {
      errors.add('Username can only contain letters, numbers, and underscores');
    }

    // Password validation (only if not using biometric)
    if (!biometricEnabled) {
      if (password.isEmpty) {
        errors.add('Password is required');
      } else if (password.length < 8) {
        errors.add('Password must be at least 8 characters');
      } else if (!_hasStrongPassword()) {
        errors.add('Password must contain at least one uppercase letter, one lowercase letter, one number, and one special character');
      }
    }

    return AuthValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
    );
  }

  /// Checks if password meets strength requirements
  bool _hasStrongPassword() {
    if (password.length < 8) return false;
    
    final hasUppercase = password.contains(RegExp(r'[A-Z]'));
    final hasLowercase = password.contains(RegExp(r'[a-z]'));
    final hasDigits = password.contains(RegExp(r'[0-9]'));
    final hasSpecialChars = password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));

    return hasUppercase && hasLowercase && hasDigits && hasSpecialChars;
  }

  /// Obscures the credentials for logging
  AuthCredentials obscure() {
    return copyWith(
      password: '***',
      metadata: {'obscured': true},
    );
  }

  @override
  List<Object?> get props => [
        username,
        password,
        rememberMe,
        biometricEnabled,
        deviceId,
        metadata,
      ];

  @override
  String toString() {
    return 'AuthCredentials(username: $username, rememberMe: $rememberMe, '
           'biometricEnabled: $biometricEnabled, deviceId: $deviceId)';
  }
}

/// Result of credential validation
class AuthValidationResult {
  const AuthValidationResult({
    required this.isValid,
    required this.errors,
  });

  /// Whether the credentials are valid
  final bool isValid;

  /// List of validation errors
  final List<String> errors;

  /// Gets the first error message
  String? get firstError => errors.isNotEmpty ? errors.first : null;

  /// Gets all errors as a single message
  String get errorMessage => errors.join('. ');
}

/// Stored credentials for offline authentication
class StoredCredentials extends Equatable {
  const StoredCredentials({
    required this.username,
    required this.passwordHash,
    required this.salt,
    required this.lastLoginDate,
    this.biometricEnabled = false,
    this.deviceId,
    this.metadata = const {},
  });

  /// Username
  final String username;

  /// Hashed password
  final String passwordHash;

  /// Salt used for password hashing
  final String salt;

  /// Last successful login date
  final DateTime lastLoginDate;

  /// Whether biometric authentication is enabled
  final bool biometricEnabled;

  /// Device identifier
  final String? deviceId;

  /// Additional metadata
  final Map<String, dynamic> metadata;

  /// Creates a copy with updated fields
  StoredCredentials copyWith({
    String? username,
    String? passwordHash,
    String? salt,
    DateTime? lastLoginDate,
    bool? biometricEnabled,
    String? deviceId,
    Map<String, dynamic>? metadata,
  }) {
    return StoredCredentials(
      username: username ?? this.username,
      passwordHash: passwordHash ?? this.passwordHash,
      salt: salt ?? this.salt,
      lastLoginDate: lastLoginDate ?? this.lastLoginDate,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      deviceId: deviceId ?? this.deviceId,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Creates StoredCredentials from a map
  factory StoredCredentials.fromMap(Map<String, dynamic> map) {
    return StoredCredentials(
      username: map['username']?.toString() ?? '',
      passwordHash: map['passwordHash']?.toString() ?? '',
      salt: map['salt']?.toString() ?? '',
      lastLoginDate: DateTime.parse(map['lastLoginDate']?.toString() ?? DateTime.now().toIso8601String()),
      biometricEnabled: map['biometricEnabled'] == true,
      deviceId: map['deviceId']?.toString(),
      metadata: map['metadata'] is Map
          ? Map<String, dynamic>.from(map['metadata'])
          : {},
    );
  }

  /// Converts to map
  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'passwordHash': passwordHash,
      'salt': salt,
      'lastLoginDate': lastLoginDate.toIso8601String(),
      'biometricEnabled': biometricEnabled,
      'deviceId': deviceId,
      'metadata': metadata,
    };
  }

  /// Converts to JSON
  Map<String, dynamic> toJson() => toMap();

  /// Creates StoredCredentials from JSON
  factory StoredCredentials.fromJson(Map<String, dynamic> json) =>
      StoredCredentials.fromMap(json);

  @override
  List<Object?> get props => [
        username,
        passwordHash,
        salt,
        lastLoginDate,
        biometricEnabled,
        deviceId,
        metadata,
      ];

  @override
  String toString() {
    return 'StoredCredentials(username: $username, '
           'biometricEnabled: $biometricEnabled, deviceId: $deviceId, '
           'lastLoginDate: $lastLoginDate)';
  }
}