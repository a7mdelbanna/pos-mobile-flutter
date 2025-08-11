# Authentication & License Manager Agent

## Overview

The Authentication & License Manager Agent is a comprehensive security component for the Flutter POS mobile application. It handles user authentication, session management, device licensing, biometric authentication, and security auditing.

## Features

### 🔐 Authentication
- Username/password validation with strong security
- Secure credential storage using Flutter Secure Storage
- JWT token generation and validation
- Session management with automatic expiry
- Offline authentication using cached credentials
- Rate limiting and brute force protection

### 📱 Biometric Authentication
- Fingerprint and Face ID support
- Secure biometric credential storage
- Fallback to password authentication
- Platform-specific biometric handling

### 🏷️ Device Licensing
- Unique device fingerprinting
- License verification against SQL Server database
- Offline license validation with caching
- License expiry checking and warnings
- Device binding to prevent license transfer
- Support for multiple license types (trial, standard, premium, enterprise)

### 🔒 Security Features
- Password hashing using PBKDF2 with salt
- Secure token storage and management
- Anti-tampering checks
- Comprehensive audit logging
- Certificate pinning support (configurable)
- Input sanitization and validation

### 🎯 Session Management
- JWT-based session tokens
- Automatic session refresh
- Configurable session timeouts
- Activity-based session extension
- Multi-session support with limits

## Architecture

```
┌─────────────────────────────────────┐
│   Auth & License Manager Agent     │
├─────────────────────────────────────┤
│  - BaseAgent Implementation        │
│  - Message Bus Integration         │
│  - Health Monitoring               │
│  - Audit Logging                   │
└─────────────┬───────────────────────┘
              │
    ┌─────────┴──────────┐
    │                    │
┌───▼─────┐         ┌────▼────┐
│Auth     │         │Security │
│Service  │         │Utils    │
└───┬─────┘         └────┬────┘
    │                    │
┌───▼────────────────────▼───┐
│   Data Models              │
│ - User                     │
│ - AuthCredentials          │
│ - DeviceLicense            │
│ - AuthSession              │
└────────────────────────────┘
```

## Installation

### 1. Dependencies

The following dependencies are already added to your `pubspec.yaml`:

```yaml
dependencies:
  # Security & Authentication
  local_auth: ^2.1.8
  jwt_decode: ^0.3.1
  crypto: ^3.0.3
  flutter_secure_storage: ^9.0.0
  device_info_plus: ^9.1.0
  
  # Existing dependencies used
  logger: ^2.0.2
  uuid: ^4.2.1
  equatable: ^2.0.5
```

### 2. Permissions

Add the required permissions to your platform-specific configuration files:

#### Android (`android/app/src/main/AndroidManifest.xml`)
```xml
<uses-permission android:name="android.permission.USE_BIOMETRIC" />
<uses-permission android:name="android.permission.USE_FINGERPRINT" />
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
```

#### iOS (`ios/Runner/Info.plist`)
```xml
<key>NSFaceIDUsageDescription</key>
<string>This app uses Face ID for secure authentication</string>
<key>NSLocalNetworkUsageDescription</key>
<string>This app needs access to local network for database connectivity</string>
```

## Usage

### 1. Service Registration

Register the agent with your service locator:

```dart
import 'package:pos_mobile/core/agents/auth_license_manager_agent.dart';
import 'package:pos_mobile/core/services/service_locator.dart';

// Initialize service locator
await serviceLocator.initialize();

// Create database service (your SQL Server connection)
final databaseService = YourDatabaseService();
serviceLocator.registerSingleton<DatabaseService>(databaseService);

// Get message bus
final messageBus = serviceLocator.get<MessageBus>();

// Create and register auth agent
final authAgent = AuthLicenseManagerAgent(
  databaseService: databaseService,
  messageBus: messageBus,
  config: const AuthLicenseConfig(
    sessionCheckInterval: Duration(minutes: 5),
    licenseCheckInterval: Duration(hours: 4),
    autoLogoutTimeout: Duration(minutes: 30),
    enableAuditLogging: true,
    enableBiometrics: true,
    maxConcurrentSessions: 1,
    offlineModeEnabled: true,
  ),
);

await serviceLocator.registerAgent(() => authAgent, autoStart: true);
```

### 2. Authentication Flow

#### Login with Username/Password
```dart
final loginResult = await messageBus.request(
  topic: 'auth.login',
  data: {
    'username': 'user@example.com',
    'password': 'securePassword123!',
    'rememberMe': true,
    'biometricEnabled': false,
  },
  timeout: const Duration(seconds: 10),
);

if (loginResult?.data['success'] == true) {
  final session = loginResult!.data['session'];
  final user = loginResult.data['user'];
  print('Login successful! Session ID: ${session['sessionId']}');
} else {
  print('Login failed: ${loginResult?.data['error']}');
}
```

#### Enable Biometric Authentication
```dart
final biometricResult = await messageBus.request(
  topic: 'auth.biometric.enable',
  data: {},
  timeout: const Duration(seconds: 10),
);

if (biometricResult?.data['success'] == true) {
  print('Biometric authentication enabled');
} else {
  print('Failed to enable biometric: ${biometricResult?.data['error']}');
}
```

#### Validate Session
```dart
final validateResult = await messageBus.request(
  topic: 'auth.validate',
  data: {},
  timeout: const Duration(seconds: 5),
);

final isValid = validateResult?.data['valid'] ?? false;
print('Session valid: $isValid');
```

#### Logout
```dart
final logoutResult = await messageBus.request(
  topic: 'auth.logout',
  data: {},
  timeout: const Duration(seconds: 5),
);

if (logoutResult?.data['success'] == true) {
  print('Logged out successfully');
}
```

### 3. License Management

#### Verify Device License
```dart
final verifyResult = await messageBus.request(
  topic: 'license.verify',
  data: {},
  timeout: const Duration(seconds: 10),
);

if (verifyResult?.data['valid'] == true) {
  final license = verifyResult!.data['license'];
  print('License valid until: ${license['expiryDate']}');
} else {
  print('License verification failed');
}
```

#### Check License Status
```dart
final statusResult = await messageBus.request(
  topic: 'license.status',
  data: {},
  timeout: const Duration(seconds: 5),
);

final status = statusResult?.data['status'];
final daysUntilExpiry = statusResult?.data['daysUntilExpiry'];
print('License status: $status, expires in $daysUntilExpiry days');
```

### 4. Security Features

#### Check User Permissions
```dart
final permissionResult = await messageBus.request(
  topic: 'user.permissions.check',
  data: {'permission': 'sales.process'},
  timeout: const Duration(seconds: 5),
);

final hasPermission = permissionResult?.data['hasPermission'] ?? false;
print('User can process sales: $hasPermission');
```

#### Get Security Audit Log
```dart
final auditResult = await messageBus.request(
  topic: 'security.audit',
  data: {
    'limit': 50,
    'eventType': 'USER_LOGIN',
    'startTime': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
  },
  timeout: const Duration(seconds: 5),
);

if (auditResult?.data['success'] == true) {
  final entries = auditResult!.data['entries'] as List;
  print('Found ${entries.length} audit entries');
}
```

## Configuration

### AuthLicenseConfig Options

```dart
const AuthLicenseConfig(
  // How often to check active sessions
  sessionCheckInterval: Duration(minutes: 5),
  
  // How often to verify device license
  licenseCheckInterval: Duration(hours: 4),
  
  // Auto-logout after inactivity
  autoLogoutTimeout: Duration(minutes: 30),
  
  // Enable security audit logging
  enableAuditLogging: true,
  
  // Enable biometric authentication
  enableBiometrics: true,
  
  // Maximum concurrent sessions per user
  maxConcurrentSessions: 1,
  
  // Enable offline authentication mode
  offlineModeEnabled: true,
)
```

## Database Schema

### Users Table
```sql
CREATE TABLE Users (
  UserID NVARCHAR(50) PRIMARY KEY,
  Username NVARCHAR(100) UNIQUE NOT NULL,
  PasswordHash NVARCHAR(255) NOT NULL,
  Role NVARCHAR(50) NOT NULL,
  IsActive BIT NOT NULL DEFAULT 1,
  CreatedDate DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
  LastLoginDate DATETIME2 NULL,
  Email NVARCHAR(255) NULL,
  FullName NVARCHAR(255) NULL
);
```

### DeviceLicenses Table
```sql
CREATE TABLE DeviceLicenses (
  DeviceID NVARCHAR(255) PRIMARY KEY,
  LicenseKey NVARCHAR(100) NOT NULL,
  UserID NVARCHAR(50) NOT NULL,
  ActivationDate DATETIME2 NOT NULL,
  ExpiryDate DATETIME2 NOT NULL,
  IsActive BIT NOT NULL DEFAULT 1,
  LicenseType NVARCHAR(50) NOT NULL DEFAULT 'standard',
  MaxConcurrentSessions INT NOT NULL DEFAULT 1,
  Features NVARCHAR(1000) NULL,
  ValidationCount INT NOT NULL DEFAULT 0,
  LastValidationDate DATETIME2 NULL,
  FOREIGN KEY (UserID) REFERENCES Users(UserID)
);
```

## Message Topics

The agent responds to the following message bus topics:

| Topic | Description | Request Data | Response |
|-------|-------------|--------------|----------|
| `auth.login` | Authenticate user | `{username, password, rememberMe, biometricEnabled}` | `{success, session, user, error}` |
| `auth.logout` | Logout current user | `{sessionId?}` | `{success, error?}` |
| `auth.refresh` | Refresh session token | `{}` | `{success, session, error?}` |
| `auth.validate` | Validate current session | `{}` | `{valid, session, user}` |
| `auth.biometric.enable` | Enable biometric auth | `{}` | `{success, error?, metadata}` |
| `auth.biometric.disable` | Disable biometric auth | `{}` | `{success, error?}` |
| `license.verify` | Verify device license | `{}` | `{valid, license}` |
| `license.status` | Get license status | `{}` | `{status, valid, license, warnings, errors}` |
| `session.extend` | Extend session | `{sessionId, extensionMinutes}` | `{success, session, error?}` |
| `security.audit` | Get audit log | `{limit?, startTime?, endTime?, eventType?}` | `{success, entries, count}` |
| `user.permissions.check` | Check user permission | `{permission}` | `{success, hasPermission, user}` |

## Security Best Practices

### 1. Password Security
- Minimum 8 characters with complexity requirements
- PBKDF2 hashing with salt
- Rate limiting on failed attempts
- Secure storage of hashed passwords

### 2. Session Security
- JWT tokens with expiration
- Secure token storage
- Activity-based session extension
- Automatic logout on inactivity

### 3. Device Security
- Unique device fingerprinting
- License binding to device
- Biometric authentication where available
- Offline validation capabilities

### 4. Network Security
- Certificate pinning (configurable)
- Input validation and sanitization
- Audit logging of all security events
- Protection against common attacks

## Troubleshooting

### Common Issues

1. **Biometric Authentication Not Working**
   - Check device biometric enrollment
   - Verify permissions in manifest files
   - Ensure biometric hardware is available

2. **License Verification Fails**
   - Check network connectivity
   - Verify database connection
   - Check license expiry date
   - Ensure device ID consistency

3. **Session Expires Too Quickly**
   - Check session timeout configuration
   - Verify activity tracking
   - Review auto-logout settings

4. **Database Connection Issues**
   - Verify SQL Server connectivity
   - Check database service configuration
   - Review connection string security

### Debug Mode

Enable debug logging to troubleshoot issues:

```dart
final authAgent = AuthLicenseManagerAgent(
  databaseService: databaseService,
  messageBus: messageBus,
  logger: Logger(level: Level.debug),
);
```

## Health Monitoring

The agent provides health check information:

```dart
final healthResult = await authAgent.performHealthCheck();
print('Health Status: ${healthResult.status}');
print('Health Score: ${healthResult.score}');
print('Issues: ${healthResult.details}');
```

Health factors monitored:
- Session validity
- License status
- Database connectivity
- Authentication success rate
- Service availability

## Performance Considerations

- Session validation is cached to reduce database queries
- License verification uses cached results when possible
- Biometric authentication uses secure hardware when available
- Audit logging is buffered and batched for efficiency
- Background tasks are optimized for battery life

## Examples

See `auth_license_manager_example.dart` for a complete working example demonstrating all features of the Authentication & License Manager Agent.