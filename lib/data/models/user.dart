import 'package:equatable/equatable.dart';

/// Represents a user in the POS system
class User extends Equatable {
  const User({
    required this.userId,
    required this.username,
    required this.role,
    required this.isActive,
    this.createdDate,
    this.lastLoginDate,
    this.email,
    this.fullName,
    this.permissions = const [],
    this.metadata = const {},
  });

  /// Unique identifier for the user
  final String userId;

  /// Username for authentication
  final String username;

  /// User's role in the system
  final UserRole role;

  /// Whether the user account is active
  final bool isActive;

  /// When the user account was created
  final DateTime? createdDate;

  /// Last successful login timestamp
  final DateTime? lastLoginDate;

  /// User's email address (optional)
  final String? email;

  /// User's full name (optional)
  final String? fullName;

  /// Specific permissions assigned to the user
  final List<String> permissions;

  /// Additional user metadata
  final Map<String, dynamic> metadata;

  /// Creates a copy with updated fields
  User copyWith({
    String? userId,
    String? username,
    UserRole? role,
    bool? isActive,
    DateTime? createdDate,
    DateTime? lastLoginDate,
    String? email,
    String? fullName,
    List<String>? permissions,
    Map<String, dynamic>? metadata,
  }) {
    return User(
      userId: userId ?? this.userId,
      username: username ?? this.username,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      createdDate: createdDate ?? this.createdDate,
      lastLoginDate: lastLoginDate ?? this.lastLoginDate,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      permissions: permissions ?? this.permissions,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Creates a User from a database map
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      userId: map['UserID']?.toString() ?? '',
      username: map['Username']?.toString() ?? '',
      role: UserRole.fromString(map['Role']?.toString()),
      isActive: map['IsActive'] == 1 || map['IsActive'] == true,
      createdDate: map['CreatedDate'] != null
          ? DateTime.tryParse(map['CreatedDate'].toString())
          : null,
      lastLoginDate: map['LastLoginDate'] != null
          ? DateTime.tryParse(map['LastLoginDate'].toString())
          : null,
      email: map['Email']?.toString(),
      fullName: map['FullName']?.toString(),
      permissions: map['Permissions'] is List
          ? List<String>.from(map['Permissions'])
          : [],
      metadata: map['Metadata'] is Map
          ? Map<String, dynamic>.from(map['Metadata'])
          : {},
    );
  }

  /// Converts the User to a database map
  Map<String, dynamic> toMap() {
    return {
      'UserID': userId,
      'Username': username,
      'Role': role.name,
      'IsActive': isActive,
      'CreatedDate': createdDate?.toIso8601String(),
      'LastLoginDate': lastLoginDate?.toIso8601String(),
      'Email': email,
      'FullName': fullName,
      'Permissions': permissions,
      'Metadata': metadata,
    };
  }

  /// Converts to JSON
  Map<String, dynamic> toJson() => toMap();

  /// Creates a User from JSON
  factory User.fromJson(Map<String, dynamic> json) => User.fromMap(json);

  /// Checks if user has a specific permission
  bool hasPermission(String permission) {
    return permissions.contains(permission) || role.hasPermission(permission);
  }

  /// Checks if user can perform an action based on role and permissions
  bool canPerform(String action) {
    return hasPermission(action) && isActive;
  }

  @override
  List<Object?> get props => [
        userId,
        username,
        role,
        isActive,
        createdDate,
        lastLoginDate,
        email,
        fullName,
        permissions,
        metadata,
      ];

  @override
  String toString() {
    return 'User(userId: $userId, username: $username, role: $role, isActive: $isActive)';
  }
}

/// User roles with associated permissions
enum UserRole {
  admin('admin'),
  manager('manager'),
  cashier('cashier'),
  viewer('viewer');

  const UserRole(this.name);
  final String name;

  /// Creates UserRole from string
  static UserRole fromString(String? role) {
    switch (role?.toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'manager':
        return UserRole.manager;
      case 'cashier':
        return UserRole.cashier;
      case 'viewer':
        return UserRole.viewer;
      default:
        return UserRole.viewer; // Default to most restrictive role
    }
  }

  /// Gets default permissions for this role
  List<String> get defaultPermissions {
    switch (this) {
      case UserRole.admin:
        return [
          'system.admin',
          'users.manage',
          'licenses.manage',
          'reports.generate',
          'sales.process',
          'inventory.manage',
          'settings.configure',
        ];
      case UserRole.manager:
        return [
          'reports.generate',
          'sales.process',
          'inventory.manage',
          'users.view',
        ];
      case UserRole.cashier:
        return [
          'sales.process',
          'inventory.view',
        ];
      case UserRole.viewer:
        return [
          'reports.view',
          'inventory.view',
        ];
    }
  }

  /// Checks if this role has a specific permission
  bool hasPermission(String permission) {
    return defaultPermissions.contains(permission);
  }

  /// Gets the priority of this role (higher number = more privileged)
  int get priority {
    switch (this) {
      case UserRole.admin:
        return 4;
      case UserRole.manager:
        return 3;
      case UserRole.cashier:
        return 2;
      case UserRole.viewer:
        return 1;
    }
  }
}