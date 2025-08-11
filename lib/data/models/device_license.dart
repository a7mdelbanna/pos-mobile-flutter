import 'package:equatable/equatable.dart';

/// Represents a device license for the POS application
class DeviceLicense extends Equatable {
  const DeviceLicense({
    required this.deviceId,
    required this.licenseKey,
    required this.userId,
    required this.activationDate,
    required this.expiryDate,
    required this.isActive,
    this.licenseType = LicenseType.standard,
    this.maxConcurrentSessions = 1,
    this.features = const [],
    this.metadata = const {},
    this.lastValidationDate,
    this.validationCount = 0,
  });

  /// Unique device identifier
  final String deviceId;

  /// License key for this device
  final String licenseKey;

  /// User ID associated with this license
  final String userId;

  /// When the license was activated
  final DateTime activationDate;

  /// When the license expires
  final DateTime expiryDate;

  /// Whether the license is currently active
  final bool isActive;

  /// Type of license
  final LicenseType licenseType;

  /// Maximum number of concurrent sessions allowed
  final int maxConcurrentSessions;

  /// Features enabled by this license
  final List<String> features;

  /// Additional license metadata
  final Map<String, dynamic> metadata;

  /// Last time the license was validated
  final DateTime? lastValidationDate;

  /// Number of times the license has been validated
  final int validationCount;

  /// Creates a copy with updated fields
  DeviceLicense copyWith({
    String? deviceId,
    String? licenseKey,
    String? userId,
    DateTime? activationDate,
    DateTime? expiryDate,
    bool? isActive,
    LicenseType? licenseType,
    int? maxConcurrentSessions,
    List<String>? features,
    Map<String, dynamic>? metadata,
    DateTime? lastValidationDate,
    int? validationCount,
  }) {
    return DeviceLicense(
      deviceId: deviceId ?? this.deviceId,
      licenseKey: licenseKey ?? this.licenseKey,
      userId: userId ?? this.userId,
      activationDate: activationDate ?? this.activationDate,
      expiryDate: expiryDate ?? this.expiryDate,
      isActive: isActive ?? this.isActive,
      licenseType: licenseType ?? this.licenseType,
      maxConcurrentSessions: maxConcurrentSessions ?? this.maxConcurrentSessions,
      features: features ?? this.features,
      metadata: metadata ?? this.metadata,
      lastValidationDate: lastValidationDate ?? this.lastValidationDate,
      validationCount: validationCount ?? this.validationCount,
    );
  }

  /// Creates DeviceLicense from a database map
  factory DeviceLicense.fromMap(Map<String, dynamic> map) {
    return DeviceLicense(
      deviceId: map['DeviceID']?.toString() ?? '',
      licenseKey: map['LicenseKey']?.toString() ?? '',
      userId: map['UserID']?.toString() ?? '',
      activationDate: DateTime.parse(
        map['ActivationDate']?.toString() ?? DateTime.now().toIso8601String(),
      ),
      expiryDate: DateTime.parse(
        map['ExpiryDate']?.toString() ?? DateTime.now().add(const Duration(days: 365)).toIso8601String(),
      ),
      isActive: map['IsActive'] == 1 || map['IsActive'] == true,
      licenseType: LicenseType.fromString(map['LicenseType']?.toString()),
      maxConcurrentSessions: map['MaxConcurrentSessions'] as int? ?? 1,
      features: map['Features'] is String
          ? map['Features'].toString().split(',').where((f) => f.isNotEmpty).toList()
          : (map['Features'] is List ? List<String>.from(map['Features']) : []),
      metadata: map['Metadata'] is Map
          ? Map<String, dynamic>.from(map['Metadata'])
          : {},
      lastValidationDate: map['LastValidationDate'] != null
          ? DateTime.tryParse(map['LastValidationDate'].toString())
          : null,
      validationCount: map['ValidationCount'] as int? ?? 0,
    );
  }

  /// Converts to database map
  Map<String, dynamic> toMap() {
    return {
      'DeviceID': deviceId,
      'LicenseKey': licenseKey,
      'UserID': userId,
      'ActivationDate': activationDate.toIso8601String(),
      'ExpiryDate': expiryDate.toIso8601String(),
      'IsActive': isActive,
      'LicenseType': licenseType.name,
      'MaxConcurrentSessions': maxConcurrentSessions,
      'Features': features.join(','),
      'Metadata': metadata,
      'LastValidationDate': lastValidationDate?.toIso8601String(),
      'ValidationCount': validationCount,
    };
  }

  /// Converts to JSON
  Map<String, dynamic> toJson() => toMap();

  /// Creates DeviceLicense from JSON
  factory DeviceLicense.fromJson(Map<String, dynamic> json) =>
      DeviceLicense.fromMap(json);

  /// Validates the license status
  LicenseValidationResult validate() {
    final now = DateTime.now();
    final errors = <String>[];
    final warnings = <String>[];

    // Check if license is active
    if (!isActive) {
      errors.add('License is deactivated');
    }

    // Check expiry date
    if (now.isAfter(expiryDate)) {
      errors.add('License has expired on ${expiryDate.toLocal()}');
    } else if (now.isAfter(expiryDate.subtract(const Duration(days: 30)))) {
      warnings.add('License will expire on ${expiryDate.toLocal()}');
    }

    // Check activation date
    if (now.isBefore(activationDate)) {
      errors.add('License is not yet active. Activation date: ${activationDate.toLocal()}');
    }

    // Validate license key format
    if (licenseKey.isEmpty || !_isValidLicenseKeyFormat(licenseKey)) {
      errors.add('Invalid license key format');
    }

    final status = errors.isNotEmpty
        ? LicenseStatus.invalid
        : warnings.isNotEmpty
            ? LicenseStatus.warning
            : LicenseStatus.valid;

    return LicenseValidationResult(
      status: status,
      errors: errors,
      warnings: warnings,
      daysUntilExpiry: expiryDate.difference(now).inDays,
      isExpiringSoon: warnings.isNotEmpty,
    );
  }

  /// Checks if license key has valid format
  bool _isValidLicenseKeyFormat(String key) {
    // Expected format: XXXX-XXXX-XXXX-XXXX (16 alphanumeric characters)
    final regex = RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$');
    return regex.hasMatch(key);
  }

  /// Checks if a specific feature is enabled
  bool hasFeature(String feature) {
    return features.contains(feature) || licenseType.defaultFeatures.contains(feature);
  }

  /// Gets all enabled features (license type defaults + custom features)
  List<String> get enabledFeatures {
    final allFeatures = <String>{};
    allFeatures.addAll(licenseType.defaultFeatures);
    allFeatures.addAll(features);
    return allFeatures.toList();
  }

  /// Checks if license is currently valid
  bool get isValid {
    final validation = validate();
    return validation.status == LicenseStatus.valid || validation.status == LicenseStatus.warning;
  }

  /// Checks if license is expired
  bool get isExpired {
    return DateTime.now().isAfter(expiryDate);
  }

  /// Gets days until expiry (negative if expired)
  int get daysUntilExpiry {
    return expiryDate.difference(DateTime.now()).inDays;
  }

  /// Creates a validation record for updating the license
  DeviceLicense markValidated() {
    return copyWith(
      lastValidationDate: DateTime.now(),
      validationCount: validationCount + 1,
    );
  }

  @override
  List<Object?> get props => [
        deviceId,
        licenseKey,
        userId,
        activationDate,
        expiryDate,
        isActive,
        licenseType,
        maxConcurrentSessions,
        features,
        metadata,
        lastValidationDate,
        validationCount,
      ];

  @override
  String toString() {
    return 'DeviceLicense(deviceId: $deviceId, licenseKey: ${licenseKey.substring(0, 4)}...${licenseKey.substring(licenseKey.length - 4)}, '
           'userId: $userId, isActive: $isActive, expiryDate: $expiryDate, licenseType: $licenseType)';
  }
}

/// Types of licenses available
enum LicenseType {
  trial('trial'),
  standard('standard'),
  premium('premium'),
  enterprise('enterprise');

  const LicenseType(this.name);
  final String name;

  /// Creates LicenseType from string
  static LicenseType fromString(String? type) {
    switch (type?.toLowerCase()) {
      case 'trial':
        return LicenseType.trial;
      case 'standard':
        return LicenseType.standard;
      case 'premium':
        return LicenseType.premium;
      case 'enterprise':
        return LicenseType.enterprise;
      default:
        return LicenseType.trial; // Default to most restrictive
    }
  }

  /// Gets default features for this license type
  List<String> get defaultFeatures {
    switch (this) {
      case LicenseType.trial:
        return [
          'pos.basic_sales',
          'inventory.view',
          'reports.basic',
        ];
      case LicenseType.standard:
        return [
          'pos.basic_sales',
          'pos.returns',
          'inventory.view',
          'inventory.update',
          'reports.basic',
          'reports.sales',
        ];
      case LicenseType.premium:
        return [
          'pos.basic_sales',
          'pos.returns',
          'pos.discounts',
          'inventory.view',
          'inventory.update',
          'inventory.manage',
          'reports.basic',
          'reports.sales',
          'reports.inventory',
          'customer.manage',
        ];
      case LicenseType.enterprise:
        return [
          'pos.basic_sales',
          'pos.returns',
          'pos.discounts',
          'pos.advanced',
          'inventory.view',
          'inventory.update',
          'inventory.manage',
          'inventory.advanced',
          'reports.basic',
          'reports.sales',
          'reports.inventory',
          'reports.advanced',
          'customer.manage',
          'user.manage',
          'system.configure',
        ];
    }
  }

  /// Gets the maximum validity period for this license type
  Duration get maxValidityPeriod {
    switch (this) {
      case LicenseType.trial:
        return const Duration(days: 30);
      case LicenseType.standard:
        return const Duration(days: 365);
      case LicenseType.premium:
        return const Duration(days: 365);
      case LicenseType.enterprise:
        return const Duration(days: 365);
    }
  }

  /// Gets the priority level (higher = more features)
  int get priority {
    switch (this) {
      case LicenseType.trial:
        return 1;
      case LicenseType.standard:
        return 2;
      case LicenseType.premium:
        return 3;
      case LicenseType.enterprise:
        return 4;
    }
  }
}

/// Status of license validation
enum LicenseStatus {
  valid,
  warning,
  invalid,
  expired,
  notActivated,
}

/// Result of license validation
class LicenseValidationResult {
  const LicenseValidationResult({
    required this.status,
    required this.errors,
    required this.warnings,
    required this.daysUntilExpiry,
    required this.isExpiringSoon,
  });

  /// Overall validation status
  final LicenseStatus status;

  /// List of validation errors
  final List<String> errors;

  /// List of validation warnings
  final List<String> warnings;

  /// Days until license expires (negative if expired)
  final int daysUntilExpiry;

  /// Whether license is expiring soon
  final bool isExpiringSoon;

  /// Whether the license is valid for use
  bool get isValid => status == LicenseStatus.valid || status == LicenseStatus.warning;

  /// Gets the first error message
  String? get firstError => errors.isNotEmpty ? errors.first : null;

  /// Gets all errors as a single message
  String get errorMessage => errors.join('. ');

  /// Gets the first warning message
  String? get firstWarning => warnings.isNotEmpty ? warnings.first : null;

  /// Gets all warnings as a single message
  String get warningMessage => warnings.join('. ');
}