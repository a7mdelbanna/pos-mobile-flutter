# SQL Server Network Manager Agent

A comprehensive SQL Server database connectivity solution for Flutter POS mobile applications, built on the BaseAgent architecture with enterprise-grade features.

## Overview

The SQL Server Network Manager Agent provides robust database connectivity with advanced features including connection pooling, automatic reconnection, health monitoring, and offline operation support. Since Flutter doesn't have native SQL Server support, this implementation uses a REST API bridge pattern to communicate with SQL Server through a backend service.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        Flutter Mobile App                           │
├─────────────────────────────────────────────────────────────────────┤
│  SQL Server Network Manager Agent                                   │
│  ├─ Connection Pool Manager (2-10 connections)                      │
│  ├─ Query Optimizer & Cache                                         │
│  ├─ Transaction Handler                                              │
│  ├─ Connection Health Monitor                                        │
│  └─ Offline Operations Queue                                         │
├─────────────────────────────────────────────────────────────────────┤
│  Database Service (HTTP/REST Bridge)                                │
│  ├─ Dio HTTP Client                                                  │
│  ├─ SQLite Local Cache                                               │
│  └─ Connectivity Monitoring                                          │
├─────────────────────────────────────────────────────────────────────┤
│  REST API Server (.NET/Node.js/etc.)                                │
│  └─ SQL Server Connection Pool                                       │
├─────────────────────────────────────────────────────────────────────┤
│  SQL Server Database                                                 │
└─────────────────────────────────────────────────────────────────────┘
```

## Key Features

### 1. Connection Pool Management
- **Configurable Pool Size**: Min 2, Max 10 connections (configurable)
- **Connection Lifecycle**: Automatic creation, validation, and cleanup
- **Load Balancing**: Distributes queries across available connections
- **Connection Aging**: Retires connections after configured lifetime

### 2. Automatic Reconnection
- **Exponential Backoff**: Increases delay between reconnection attempts
- **Circuit Breaker Pattern**: Prevents excessive reconnection attempts
- **Failure Classification**: Distinguishes between transient and permanent failures
- **Connection Validation**: Periodic health checks to ensure connection viability

### 3. Health Monitoring
- **Real-time Status**: Continuous monitoring of connection health
- **Performance Metrics**: Response time, success rate, error tracking
- **Degradation Detection**: Identifies performance issues early
- **Health Scoring**: Quantitative health assessment (0.0-1.0)

### 4. Query Management
- **Prepared Statements**: SQL injection prevention through parameterization
- **Query Caching**: Configurable result caching with TTL
- **Timeout Management**: Per-query and global timeout configuration
- **Batch Operations**: Efficient bulk query execution

### 5. Transaction Support
- **ACID Compliance**: Full transaction support with isolation levels
- **Savepoints**: Nested transaction rollback capability
- **Deadlock Detection**: Automatic retry with exponential backoff
- **Transaction Timeouts**: Automatic cleanup of long-running transactions

### 6. Offline Operation Support
- **Operation Queuing**: Stores operations for later execution
- **Local Caching**: SQLite-based local data storage
- **Automatic Sync**: Processes queued operations when connection restores
- **Graceful Degradation**: Switches to cached data when offline

## Quick Start

### 1. Installation

Add the required dependencies to your `pubspec.yaml`:

```yaml
dependencies:
  sqflite: ^2.3.0
  dio: ^5.3.0
  connectivity_plus: ^5.0.1
  logger: ^2.0.2
  uuid: ^4.2.1
  rxdart: ^0.27.7
```

### 2. Configuration

```dart
import 'package:your_app/core/agents/sql_server_network_manager_agent.dart';
import 'package:your_app/data/models/database_config.dart';

// Production configuration
final config = DatabaseConfig.production(
  server: 'your-sql-server.company.com',
  database: 'POS_Database',
  username: 'pos_app_user',
  password: 'secure_password',
  apiServerBaseUrl: 'https://your-api-server.com/api',
);

// Development configuration
final devConfig = DatabaseConfig.development(
  server: 'localhost',
  database: 'POS_Development',
  username: 'dev_user',
  password: 'dev_password',
  apiServerBaseUrl: 'http://localhost:5000/api',
);
```

### 3. Agent Initialization

```dart
// Create message bus
final messageBus = MessageBus();

// Create and initialize the agent
final sqlAgent = SqlServerNetworkManagerAgent(
  config: config,
  messageBus: messageBus,
  logger: Logger(),
);

// Initialize and start
await sqlAgent.initialize();
await sqlAgent.start();
```

## Usage Examples

### Basic Query Execution

```dart
// SELECT query with caching
final response = await messageBus.request(
  topic: 'database.query',
  data: {
    'sql': 'SELECT * FROM Products WHERE Category = @Category',
    'parameters': [
      {'name': '@Category', 'value': 'Electronics', 'sqlType': 'NVARCHAR'},
    ],
    'useCache': true,
    'cacheDuration': 300000, // 5 minutes
  },
);

if (response?.data['success'] == true) {
  final products = response!.data['data'] as List<Map<String, dynamic>>;
  // Process products...
}
```

### Transaction Management

```dart
// Begin transaction
final txResponse = await messageBus.request(
  topic: 'database.transaction.begin',
  data: {'isolationLevel': 'READ_COMMITTED'},
);

final transactionId = txResponse!.data['transactionId'];

try {
  // Execute operations within transaction
  await messageBus.request(
    topic: 'database.execute',
    data: {
      'sql': 'INSERT INTO Orders (...) VALUES (...)',
      'parameters': [...],
      'transactionId': transactionId,
    },
  );

  // Commit transaction
  await messageBus.request(
    topic: 'database.transaction.commit',
    data: {'transactionId': transactionId},
  );
} catch (e) {
  // Rollback on error
  await messageBus.request(
    topic: 'database.transaction.rollback',
    data: {'transactionId': transactionId},
  );
}
```

### Stored Procedure Execution

```dart
final response = await messageBus.request(
  topic: 'database.stored_procedure',
  data: {
    'procedureName': 'sp_GetSalesReport',
    'parameters': [
      {'name': '@StartDate', 'value': '2024-01-01', 'sqlType': 'DATE'},
      {'name': '@EndDate', 'value': '2024-01-31', 'sqlType': 'DATE'},
      {'name': '@TotalSales', 'value': null, 'sqlType': 'DECIMAL', 'isOutput': true},
    ],
  },
);

if (response?.data['success'] == true) {
  final resultSets = response!.data['resultSets'];
  final outputParams = response.data['outputParameters'];
  final totalSales = outputParams['@TotalSales'];
}
```

### Health Monitoring

```dart
// Subscribe to connection status changes
messageBus.subscribe(
  topic: 'database.connection.status_changed',
  handler: ConnectionStatusHandler(),
);

// Get current status
final statusResponse = await messageBus.request(
  topic: 'database.connection.status',
  data: {},
);

final connectionStatus = statusResponse?.data['status'];
final isConnected = statusResponse?.data['isConnected'] ?? false;
```

## Configuration Options

### Database Configuration

```dart
final config = DatabaseConfig(
  // Connection Settings
  server: 'your-server.com',
  database: 'your_database',
  username: 'username',
  password: 'password',
  port: 1433,
  instanceName: 'SQLEXPRESS', // Optional
  
  // Timeout Configuration
  connectionTimeout: Duration(seconds: 30),
  commandTimeout: Duration(minutes: 2),
  
  // Security Settings
  enableEncryption: true,
  trustServerCertificate: false,
  validateCertificate: true,
  
  // Connection Pool Settings
  minPoolSize: 2,
  maxPoolSize: 10,
  connectionLifetime: Duration(minutes: 30),
  connectionPoolingEnabled: true,
  
  // Retry Configuration
  retryAttempts: 3,
  retryDelay: Duration(seconds: 5),
  
  // API Configuration
  apiServerBaseUrl: 'https://your-api.com/api',
  apiTimeout: Duration(seconds: 30),
);
```

### Health Check Configuration

```dart
final healthConfig = HealthCheckConfig.critical(); // For critical components

// Or custom configuration
final customHealthConfig = HealthCheckConfig(
  interval: Duration(seconds: 30),
  timeout: Duration(seconds: 5),
  retryCount: 3,
  enableContinuousMonitoring: true,
  healthThreshold: 0.7,
  criticalThreshold: 0.3,
);
```

## Message Topics

The agent responds to the following message topics:

### Query Operations
- `database.query` - Execute SELECT queries
- `database.execute` - Execute INSERT/UPDATE/DELETE
- `database.batch` - Execute multiple queries
- `database.stored_procedure` - Execute stored procedures

### Transaction Management
- `database.transaction.begin` - Start transaction
- `database.transaction.commit` - Commit transaction
- `database.transaction.rollback` - Rollback transaction

### Connection Management
- `database.connection.test` - Test connection
- `database.connection.status` - Get connection status
- `database.statistics` - Get performance statistics
- `database.cache.clear` - Clear query cache

### System Events
- `system.network.changed` - Network connectivity change
- `system.config.update` - Configuration update

## Performance Optimization

### Connection Pool Tuning

```dart
// High-traffic scenarios
final config = DatabaseConfig(
  minPoolSize: 5,
  maxPoolSize: 20,
  connectionLifetime: Duration(minutes: 15),
);

// Low-traffic scenarios
final config = DatabaseConfig(
  minPoolSize: 1,
  maxPoolSize: 3,
  connectionLifetime: Duration(hours: 2),
);
```

### Query Caching

```dart
// Cache frequently accessed data
await messageBus.request(
  topic: 'database.query',
  data: {
    'sql': 'SELECT * FROM Categories',
    'useCache': true,
    'cacheDuration': 1800000, // 30 minutes
  },
);
```

### Batch Operations

```dart
// Process multiple operations efficiently
await messageBus.request(
  topic: 'database.batch',
  data: {
    'queries': [
      'UPDATE Products SET Price = @Price1 WHERE ID = @ID1',
      'UPDATE Products SET Price = @Price2 WHERE ID = @ID2',
      // ... more queries
    ],
    'parameterSets': [
      [{'name': '@Price1', 'value': 29.99}, {'name': '@ID1', 'value': 1}],
      [{'name': '@Price2', 'value': 39.99}, {'name': '@ID2', 'value': 2}],
      // ... more parameters
    ],
  },
);
```

## Error Handling

### Connection Errors

```dart
// The agent automatically handles:
// - Network timeouts
// - Connection failures
// - Server unavailability
// - Authentication errors

// Monitor connection failures
messageBus.subscribe(
  topic: 'database.connection.failed',
  handler: ConnectionFailureHandler(),
);
```

### Query Errors

```dart
final response = await messageBus.request(
  topic: 'database.query',
  data: {...},
);

if (response?.data['success'] != true) {
  final error = response?.data['error'];
  final errorCode = response?.data['errorCode'];
  final isRecoverable = response?.data['isRecoverable'] ?? false;
  
  if (isRecoverable) {
    // Retry logic
    await Future.delayed(Duration(seconds: 1));
    // Retry the operation...
  } else {
    // Handle permanent error
    logger.e('Permanent database error: $error');
  }
}
```

## Offline Support

### Automatic Queuing

When the network is unavailable, operations are automatically queued:

```dart
// This operation will be queued if offline
await messageBus.request(
  topic: 'database.execute',
  data: {
    'sql': 'INSERT INTO Sales (...) VALUES (...)',
    'parameters': [...],
  },
);

// Operations are automatically processed when connection restores
```

### Cached Data Access

```dart
// The agent automatically falls back to cached data
final products = await getProductsWithOfflineSupport();
// Returns cached data if network is unavailable
```

## Monitoring and Diagnostics

### Statistics

```dart
final stats = await messageBus.request(
  topic: 'database.statistics',
  data: {},
);

final statistics = stats?.data;
print('Success rate: ${statistics['successRate']}%');
print('Average response time: ${statistics['averageResponseTime']}ms');
print('Active connections: ${statistics['activeConnections']}');
```

### Health Monitoring

```dart
// The agent provides comprehensive health information
final healthResult = await sqlAgent.performHealthCheck();

print('Health status: ${healthResult.status}');
print('Health score: ${healthResult.score}');
print('Response time: ${healthResult.responseTime.inMilliseconds}ms');
print('Recommendations: ${healthResult.recommendations}');
```

## Best Practices

### 1. Connection Management
- Use appropriate pool sizes based on your application load
- Monitor connection health regularly
- Implement proper error handling for connection failures

### 2. Query Optimization
- Use parameterized queries to prevent SQL injection
- Implement appropriate caching strategies
- Monitor query performance and optimize slow queries

### 3. Transaction Management
- Keep transactions as short as possible
- Use appropriate isolation levels
- Always handle transaction rollbacks properly

### 4. Offline Scenarios
- Design your UI to handle offline states gracefully
- Implement local data caching for critical operations
- Provide user feedback when operating offline

### 5. Security
- Always use encrypted connections in production
- Validate server certificates
- Use strong authentication credentials
- Regularly rotate passwords and connection strings

## Troubleshooting

### Common Issues

1. **Connection Timeouts**
   ```
   Solution: Increase connectionTimeout or check network connectivity
   ```

2. **Pool Exhaustion**
   ```
   Solution: Increase maxPoolSize or investigate connection leaks
   ```

3. **High Response Times**
   ```
   Solution: Optimize queries, check server performance, or increase connection pool
   ```

4. **Authentication Failures**
   ```
   Solution: Verify credentials, check SQL Server permissions
   ```

5. **Offline Queue Growing**
   ```
   Solution: Check network connectivity, monitor queue size limits
   ```

### Debugging

Enable detailed logging:

```dart
final logger = Logger(
  level: Level.debug,
  printer: PrettyPrinter(
    methodCount: 3,
    errorMethodCount: 8,
    lineLength: 120,
    colors: true,
    printEmojis: true,
    printTime: true,
  ),
);
```

Monitor agent health:

```dart
// Subscribe to all database-related events
messageBus.subscribe(
  topic: 'database.*',
  handler: DebugMessageHandler(),
);
```

## API Server Implementation

The SQL Server Network Manager Agent requires a backend API server to bridge Flutter to SQL Server. Here's a sample endpoint structure:

### Required Endpoints

- `POST /connection/test` - Test database connection
- `POST /connection/health` - Health check
- `POST /query/execute` - Execute queries
- `POST /query/batch` - Batch operations
- `POST /query/stored-procedure` - Stored procedures
- `POST /transaction/begin` - Begin transaction
- `POST /transaction/commit` - Commit transaction
- `POST /transaction/rollback` - Rollback transaction

### Sample .NET Implementation

```csharp
[ApiController]
[Route("api/[controller]")]
public class QueryController : ControllerBase
{
    private readonly IConnectionManager _connectionManager;
    
    [HttpPost("execute")]
    public async Task<IActionResult> ExecuteQuery([FromBody] QueryRequest request)
    {
        try
        {
            using var connection = await _connectionManager.GetConnectionAsync();
            using var command = new SqlCommand(request.Sql, connection);
            
            // Add parameters
            foreach (var param in request.Parameters)
            {
                command.Parameters.AddWithValue(param.Name, param.Value ?? DBNull.Value);
            }
            
            // Execute and return results
            var result = await ExecuteQueryAsync(command, request.ExpectsResult);
            return Ok(result);
        }
        catch (Exception ex)
        {
            return BadRequest(new { error = ex.Message });
        }
    }
}
```

## License

This implementation is part of the POS Mobile application and follows the project's licensing terms.

## Support

For issues and questions:
1. Check the troubleshooting section above
2. Review the example implementations
3. Check agent health and statistics
4. Enable debug logging for detailed diagnostics

---

*SQL Server Network Manager Agent - Enterprise-grade database connectivity for Flutter applications*