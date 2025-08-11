import 'package:equatable/equatable.dart';

/// Database connection configuration for SQL Server
class DatabaseConfig extends Equatable {
  const DatabaseConfig({
    required this.server,
    required this.database,
    required this.username,
    required this.password,
    this.port = 1433,
    this.instanceName,
    this.connectionTimeout = const Duration(seconds: 30),
    this.commandTimeout = const Duration(seconds: 30),
    this.enableEncryption = true,
    this.trustServerCertificate = false,
    this.applicationName = 'POS_Mobile',
    this.minPoolSize = 2,
    this.maxPoolSize = 10,
    this.connectionLifetime = const Duration(minutes: 30),
    this.retryAttempts = 3,
    this.retryDelay = const Duration(seconds: 5),
    this.enableMultipleActiveResultSets = true,
    this.packetSize = 4096,
    this.workstationId,
    this.loadBalanceTimeout = const Duration(seconds: 0),
    this.networkLibrary,
    this.apiServerBaseUrl,
    this.apiTimeout = const Duration(seconds: 30),
    this.enableCompression = false,
    this.connectionPoolingEnabled = true,
    this.validateCertificate = true,
  });

  // Connection Parameters
  final String server;
  final String database;
  final String username;
  final String password;
  final int port;
  final String? instanceName;
  
  // Timeout Configuration  
  final Duration connectionTimeout;
  final Duration commandTimeout;
  
  // Security Configuration
  final bool enableEncryption;
  final bool trustServerCertificate;
  final bool validateCertificate;
  
  // Application Configuration
  final String applicationName;
  final String? workstationId;
  final String? networkLibrary;
  
  // Connection Pool Configuration
  final int minPoolSize;
  final int maxPoolSize;
  final Duration connectionLifetime;
  final bool connectionPoolingEnabled;
  
  // Retry Configuration
  final int retryAttempts;
  final Duration retryDelay;
  
  // Advanced Configuration
  final bool enableMultipleActiveResultSets;
  final int packetSize;
  final Duration loadBalanceTimeout;
  final bool enableCompression;
  
  // REST API Bridge Configuration (for Flutter)
  final String? apiServerBaseUrl;
  final Duration apiTimeout;

  /// Creates a connection string for .NET SQL Server connections
  /// Note: This is used for backend API documentation
  String get connectionString {
    final buffer = StringBuffer();
    
    // Server configuration
    if (instanceName != null) {
      buffer.write('Server=$server\\$instanceName,$port;');
    } else {
      buffer.write('Server=$server,$port;');
    }
    
    buffer.write('Database=$database;');
    buffer.write('User Id=$username;');
    buffer.write('Password=$password;');
    
    // Timeout configuration
    buffer.write('Connection Timeout=${connectionTimeout.inSeconds};');
    buffer.write('Command Timeout=${commandTimeout.inSeconds};');
    
    // Security configuration
    buffer.write('Encrypt=${enableEncryption ? 'True' : 'False'};');
    buffer.write('TrustServerCertificate=${trustServerCertificate ? 'True' : 'False'};');
    
    // Application configuration
    buffer.write('Application Name=$applicationName;');
    if (workstationId != null) {
      buffer.write('Workstation ID=$workstationId;');
    }
    
    // Connection pool configuration
    buffer.write('Min Pool Size=$minPoolSize;');
    buffer.write('Max Pool Size=$maxPoolSize;');
    buffer.write('Connection Lifetime=${connectionLifetime.inSeconds};');
    buffer.write('Pooling=${connectionPoolingEnabled ? 'True' : 'False'};');
    
    // Advanced configuration
    buffer.write('MultipleActiveResultSets=${enableMultipleActiveResultSets ? 'True' : 'False'};');
    buffer.write('Packet Size=$packetSize;');
    
    if (loadBalanceTimeout.inSeconds > 0) {
      buffer.write('Load Balance Timeout=${loadBalanceTimeout.inSeconds};');
    }
    
    if (networkLibrary != null) {
      buffer.write('Network Library=$networkLibrary;');
    }
    
    return buffer.toString();
  }

  /// Creates API configuration for REST bridge calls
  Map<String, dynamic> get apiConfig => {
    'baseUrl': apiServerBaseUrl,
    'timeout': apiTimeout.inMilliseconds,
    'connectionConfig': {
      'server': server,
      'database': database,
      'port': port,
      'instanceName': instanceName,
      'connectionTimeout': connectionTimeout.inSeconds,
      'commandTimeout': commandTimeout.inSeconds,
      'enableEncryption': enableEncryption,
      'trustServerCertificate': trustServerCertificate,
      'minPoolSize': minPoolSize,
      'maxPoolSize': maxPoolSize,
      'connectionLifetime': connectionLifetime.inSeconds,
      'retryAttempts': retryAttempts,
      'retryDelay': retryDelay.inSeconds,
      'enableMultipleActiveResultSets': enableMultipleActiveResultSets,
      'packetSize': packetSize,
      'applicationName': applicationName,
      'workstationId': workstationId,
    },
    'headers': {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Application-Name': applicationName,
      if (workstationId != null) 'X-Workstation-ID': workstationId!,
    },
  };

  /// Creates a copy with updated values
  DatabaseConfig copyWith({
    String? server,
    String? database,
    String? username,
    String? password,
    int? port,
    String? instanceName,
    Duration? connectionTimeout,
    Duration? commandTimeout,
    bool? enableEncryption,
    bool? trustServerCertificate,
    String? applicationName,
    int? minPoolSize,
    int? maxPoolSize,
    Duration? connectionLifetime,
    int? retryAttempts,
    Duration? retryDelay,
    bool? enableMultipleActiveResultSets,
    int? packetSize,
    String? workstationId,
    Duration? loadBalanceTimeout,
    String? networkLibrary,
    String? apiServerBaseUrl,
    Duration? apiTimeout,
    bool? enableCompression,
    bool? connectionPoolingEnabled,
    bool? validateCertificate,
  }) {
    return DatabaseConfig(
      server: server ?? this.server,
      database: database ?? this.database,
      username: username ?? this.username,
      password: password ?? this.password,
      port: port ?? this.port,
      instanceName: instanceName ?? this.instanceName,
      connectionTimeout: connectionTimeout ?? this.connectionTimeout,
      commandTimeout: commandTimeout ?? this.commandTimeout,
      enableEncryption: enableEncryption ?? this.enableEncryption,
      trustServerCertificate: trustServerCertificate ?? this.trustServerCertificate,
      applicationName: applicationName ?? this.applicationName,
      minPoolSize: minPoolSize ?? this.minPoolSize,
      maxPoolSize: maxPoolSize ?? this.maxPoolSize,
      connectionLifetime: connectionLifetime ?? this.connectionLifetime,
      retryAttempts: retryAttempts ?? this.retryAttempts,
      retryDelay: retryDelay ?? this.retryDelay,
      enableMultipleActiveResultSets: enableMultipleActiveResultSets ?? this.enableMultipleActiveResultSets,
      packetSize: packetSize ?? this.packetSize,
      workstationId: workstationId ?? this.workstationId,
      loadBalanceTimeout: loadBalanceTimeout ?? this.loadBalanceTimeout,
      networkLibrary: networkLibrary ?? this.networkLibrary,
      apiServerBaseUrl: apiServerBaseUrl ?? this.apiServerBaseUrl,
      apiTimeout: apiTimeout ?? this.apiTimeout,
      enableCompression: enableCompression ?? this.enableCompression,
      connectionPoolingEnabled: connectionPoolingEnabled ?? this.connectionPoolingEnabled,
      validateCertificate: validateCertificate ?? this.validateCertificate,
    );
  }

  /// Factory constructor for development environment
  factory DatabaseConfig.development({
    required String server,
    required String database,
    required String username,
    required String password,
    String? apiServerBaseUrl,
  }) {
    return DatabaseConfig(
      server: server,
      database: database,
      username: username,
      password: password,
      port: 1433,
      connectionTimeout: const Duration(seconds: 15),
      commandTimeout: const Duration(seconds: 30),
      enableEncryption: false,
      trustServerCertificate: true,
      minPoolSize: 1,
      maxPoolSize: 5,
      retryAttempts: 2,
      apiServerBaseUrl: apiServerBaseUrl ?? 'http://localhost:5000/api',
      validateCertificate: false,
    );
  }

  /// Factory constructor for production environment
  factory DatabaseConfig.production({
    required String server,
    required String database,
    required String username,
    required String password,
    required String apiServerBaseUrl,
    String? instanceName,
  }) {
    return DatabaseConfig(
      server: server,
      database: database,
      username: username,
      password: password,
      instanceName: instanceName,
      port: 1433,
      connectionTimeout: const Duration(seconds: 30),
      commandTimeout: const Duration(minutes: 2),
      enableEncryption: true,
      trustServerCertificate: false,
      minPoolSize: 2,
      maxPoolSize: 10,
      connectionLifetime: const Duration(minutes: 30),
      retryAttempts: 3,
      retryDelay: const Duration(seconds: 5),
      apiServerBaseUrl: apiServerBaseUrl,
      validateCertificate: true,
    );
  }

  /// Validates the configuration
  bool get isValid {
    if (server.isEmpty || database.isEmpty || username.isEmpty) return false;
    if (minPoolSize <= 0 || maxPoolSize <= 0 || minPoolSize > maxPoolSize) return false;
    if (port <= 0 || port > 65535) return false;
    if (connectionTimeout.inSeconds <= 0 || commandTimeout.inSeconds <= 0) return false;
    if (retryAttempts < 0 || retryDelay.inSeconds < 0) return false;
    if (packetSize < 512 || packetSize > 32767) return false;
    return true;
  }

  /// Gets configuration validation errors
  List<String> get validationErrors {
    final errors = <String>[];
    
    if (server.isEmpty) errors.add('Server is required');
    if (database.isEmpty) errors.add('Database is required');
    if (username.isEmpty) errors.add('Username is required');
    
    if (minPoolSize <= 0) errors.add('Minimum pool size must be greater than 0');
    if (maxPoolSize <= 0) errors.add('Maximum pool size must be greater than 0');
    if (minPoolSize > maxPoolSize) errors.add('Minimum pool size cannot be greater than maximum pool size');
    
    if (port <= 0 || port > 65535) errors.add('Port must be between 1 and 65535');
    
    if (connectionTimeout.inSeconds <= 0) errors.add('Connection timeout must be greater than 0');
    if (commandTimeout.inSeconds <= 0) errors.add('Command timeout must be greater than 0');
    
    if (retryAttempts < 0) errors.add('Retry attempts cannot be negative');
    if (retryDelay.inSeconds < 0) errors.add('Retry delay cannot be negative');
    
    if (packetSize < 512 || packetSize > 32767) errors.add('Packet size must be between 512 and 32767');
    
    if (apiServerBaseUrl != null && apiServerBaseUrl!.isEmpty) {
      errors.add('API server base URL cannot be empty if provided');
    }
    
    return errors;
  }

  @override
  List<Object?> get props => [
    server,
    database,
    username,
    password,
    port,
    instanceName,
    connectionTimeout,
    commandTimeout,
    enableEncryption,
    trustServerCertificate,
    applicationName,
    minPoolSize,
    maxPoolSize,
    connectionLifetime,
    retryAttempts,
    retryDelay,
    enableMultipleActiveResultSets,
    packetSize,
    workstationId,
    loadBalanceTimeout,
    networkLibrary,
    apiServerBaseUrl,
    apiTimeout,
    enableCompression,
    connectionPoolingEnabled,
    validateCertificate,
  ];

  @override
  String toString() {
    return 'DatabaseConfig(server: $server, database: $database, '
           'port: $port, minPoolSize: $minPoolSize, maxPoolSize: $maxPoolSize, '
           'connectionTimeout: ${connectionTimeout.inSeconds}s, '
           'commandTimeout: ${commandTimeout.inSeconds}s, '
           'encryption: $enableEncryption, pooling: $connectionPoolingEnabled)';
  }
}