import 'package:equatable/equatable.dart';

/// Represents the result of a database query
class QueryResult<T> extends Equatable {
  const QueryResult({
    required this.success,
    this.data,
    this.rowsAffected = 0,
    this.executionTime,
    this.error,
    this.errorCode,
    this.sqlState,
    this.metadata,
    this.warnings = const [],
    this.queryId,
    this.connectionId,
    this.timestamp,
  });

  /// Whether the query executed successfully
  final bool success;

  /// The result data (for SELECT queries)
  final T? data;

  /// Number of rows affected (for INSERT, UPDATE, DELETE)
  final int rowsAffected;

  /// Time taken to execute the query
  final Duration? executionTime;

  /// Error message if query failed
  final String? error;

  /// SQL Server error code
  final int? errorCode;

  /// SQL state code
  final String? sqlState;

  /// Additional metadata about the query execution
  final Map<String, dynamic>? metadata;

  /// Non-fatal warnings from query execution
  final List<String> warnings;

  /// Unique identifier for the query execution
  final String? queryId;

  /// Connection identifier used for the query
  final String? connectionId;

  /// Timestamp when the query was executed
  final DateTime? timestamp;

  /// Creates a successful query result
  factory QueryResult.success({
    T? data,
    int rowsAffected = 0,
    Duration? executionTime,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
  }) {
    return QueryResult<T>(
      success: true,
      data: data,
      rowsAffected: rowsAffected,
      executionTime: executionTime,
      metadata: metadata,
      warnings: warnings,
      queryId: queryId,
      connectionId: connectionId,
      timestamp: DateTime.now(),
    );
  }

  /// Creates a failed query result
  factory QueryResult.failure({
    required String error,
    int? errorCode,
    String? sqlState,
    Duration? executionTime,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
  }) {
    return QueryResult<T>(
      success: false,
      error: error,
      errorCode: errorCode,
      sqlState: sqlState,
      executionTime: executionTime,
      metadata: metadata,
      warnings: warnings,
      queryId: queryId,
      connectionId: connectionId,
      timestamp: DateTime.now(),
    );
  }

  /// Creates a query result from an exception
  factory QueryResult.fromException({
    required Exception exception,
    Duration? executionTime,
    String? queryId,
    String? connectionId,
  }) {
    String error = exception.toString();
    int? errorCode;
    String? sqlState;

    // Try to extract SQL Server specific error information
    if (error.contains('SqlException')) {
      final errorCodeMatch = RegExp(r'Number: (\d+)').firstMatch(error);
      if (errorCodeMatch != null) {
        errorCode = int.tryParse(errorCodeMatch.group(1) ?? '');
      }

      final sqlStateMatch = RegExp(r'State: (\w+)').firstMatch(error);
      if (sqlStateMatch != null) {
        sqlState = sqlStateMatch.group(1);
      }
    }

    return QueryResult<T>(
      success: false,
      error: error,
      errorCode: errorCode,
      sqlState: sqlState,
      executionTime: executionTime,
      queryId: queryId,
      connectionId: connectionId,
      timestamp: DateTime.now(),
    );
  }

  /// Whether this result contains data
  bool get hasData => success && data != null;

  /// Whether this result has warnings
  bool get hasWarnings => warnings.isNotEmpty;

  /// Whether this is a timeout error
  bool get isTimeoutError => error?.toLowerCase().contains('timeout') ?? false;

  /// Whether this is a connection error
  bool get isConnectionError {
    if (error == null) return false;
    final errorLower = error!.toLowerCase();
    return errorLower.contains('connection') || 
           errorLower.contains('network') || 
           errorLower.contains('login');
  }

  /// Whether this is a SQL syntax error
  bool get isSqlError {
    if (errorCode == null) return false;
    // Common SQL Server syntax error codes
    return [102, 156, 207, 208, 2812].contains(errorCode);
  }

  /// Whether this is a permission error
  bool get isPermissionError {
    if (errorCode == null) return false;
    // Common SQL Server permission error codes
    return [229, 230, 262, 297].contains(errorCode);
  }

  /// Whether this error is recoverable (transient)
  bool get isRecoverable {
    if (success) return false;
    if (isTimeoutError || isConnectionError) return true;
    if (errorCode == null) return false;
    
    // SQL Server transient error codes
    final transientErrorCodes = [
      -2, // Timeout
      2, // Network error
      53, // Network path not found
      121, // Semaphore timeout
      1205, // Deadlock
      1222, // Lock request timeout
      8645, // Timeout waiting for memory resource
      8651, // Low memory condition
    ];
    
    return transientErrorCodes.contains(errorCode);
  }

  /// Gets a user-friendly error message
  String get friendlyError {
    if (success) return 'No error';
    
    if (isTimeoutError) {
      return 'Query timed out. Please try again.';
    }
    
    if (isConnectionError) {
      return 'Connection error. Please check your network connection.';
    }
    
    if (isSqlError) {
      return 'SQL syntax error. Please check your query.';
    }
    
    if (isPermissionError) {
      return 'Permission denied. Please check your access rights.';
    }
    
    // Return the original error if no specific case matches
    return error ?? 'Unknown error occurred';
  }

  /// Converts the result to a Map for serialization
  Map<String, dynamic> toMap() {
    return {
      'success': success,
      'data': data,
      'rowsAffected': rowsAffected,
      'executionTimeMs': executionTime?.inMilliseconds,
      'error': error,
      'errorCode': errorCode,
      'sqlState': sqlState,
      'metadata': metadata,
      'warnings': warnings,
      'queryId': queryId,
      'connectionId': connectionId,
      'timestamp': timestamp?.toIso8601String(),
      'hasData': hasData,
      'hasWarnings': hasWarnings,
      'isTimeoutError': isTimeoutError,
      'isConnectionError': isConnectionError,
      'isSqlError': isSqlError,
      'isPermissionError': isPermissionError,
      'isRecoverable': isRecoverable,
    };
  }

  /// Creates a QueryResult from a Map
  factory QueryResult.fromMap(Map<String, dynamic> map) {
    return QueryResult<T>(
      success: map['success'] ?? false,
      data: map['data'] as T?,
      rowsAffected: map['rowsAffected'] ?? 0,
      executionTime: map['executionTimeMs'] != null 
          ? Duration(milliseconds: map['executionTimeMs']) 
          : null,
      error: map['error'],
      errorCode: map['errorCode'],
      sqlState: map['sqlState'],
      metadata: map['metadata']?.cast<String, dynamic>(),
      warnings: (map['warnings'] as List<dynamic>?)?.cast<String>() ?? [],
      queryId: map['queryId'],
      connectionId: map['connectionId'],
      timestamp: map['timestamp'] != null 
          ? DateTime.parse(map['timestamp']) 
          : null,
    );
  }

  /// Creates a copy with updated values
  QueryResult<T> copyWith({
    bool? success,
    T? data,
    int? rowsAffected,
    Duration? executionTime,
    String? error,
    int? errorCode,
    String? sqlState,
    Map<String, dynamic>? metadata,
    List<String>? warnings,
    String? queryId,
    String? connectionId,
    DateTime? timestamp,
  }) {
    return QueryResult<T>(
      success: success ?? this.success,
      data: data ?? this.data,
      rowsAffected: rowsAffected ?? this.rowsAffected,
      executionTime: executionTime ?? this.executionTime,
      error: error ?? this.error,
      errorCode: errorCode ?? this.errorCode,
      sqlState: sqlState ?? this.sqlState,
      metadata: metadata ?? this.metadata,
      warnings: warnings ?? this.warnings,
      queryId: queryId ?? this.queryId,
      connectionId: connectionId ?? this.connectionId,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  @override
  List<Object?> get props => [
    success,
    data,
    rowsAffected,
    executionTime,
    error,
    errorCode,
    sqlState,
    metadata,
    warnings,
    queryId,
    connectionId,
    timestamp,
  ];

  @override
  String toString() {
    if (success) {
      return 'QueryResult.success(data: ${data != null ? 'present' : 'null'}, '
             'rowsAffected: $rowsAffected, '
             'executionTime: ${executionTime?.inMilliseconds}ms)';
    } else {
      return 'QueryResult.failure(error: $error, errorCode: $errorCode, '
             'executionTime: ${executionTime?.inMilliseconds}ms)';
    }
  }
}

/// Specialized query result for batch operations
class BatchQueryResult extends QueryResult<List<QueryResult>> {
  const BatchQueryResult({
    required bool success,
    List<QueryResult>? results,
    int totalRowsAffected = 0,
    Duration? executionTime,
    String? error,
    int? errorCode,
    String? sqlState,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
    DateTime? timestamp,
  }) : super(
    success: success,
    data: results,
    rowsAffected: totalRowsAffected,
    executionTime: executionTime,
    error: error,
    errorCode: errorCode,
    sqlState: sqlState,
    metadata: metadata,
    warnings: warnings,
    queryId: queryId,
    connectionId: connectionId,
    timestamp: timestamp,
  );

  /// Individual query results
  List<QueryResult> get results => data ?? [];

  /// Number of successful queries in the batch
  int get successfulQueries => results.where((r) => r.success).length;

  /// Number of failed queries in the batch
  int get failedQueries => results.where((r) => !r.success).length;

  /// Whether all queries in the batch succeeded
  bool get allSuccessful => success && failedQueries == 0;

  /// Whether any query in the batch succeeded
  bool get anySuccessful => successfulQueries > 0;

  /// Creates a successful batch result
  factory BatchQueryResult.success({
    required List<QueryResult> results,
    Duration? executionTime,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
  }) {
    final totalRowsAffected = results.fold<int>(
      0, (sum, result) => sum + result.rowsAffected
    );

    return BatchQueryResult(
      success: true,
      results: results,
      totalRowsAffected: totalRowsAffected,
      executionTime: executionTime,
      metadata: metadata,
      warnings: warnings,
      queryId: queryId,
      connectionId: connectionId,
      timestamp: DateTime.now(),
    );
  }

  /// Creates a failed batch result
  factory BatchQueryResult.failure({
    required String error,
    List<QueryResult>? partialResults,
    int? errorCode,
    String? sqlState,
    Duration? executionTime,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
  }) {
    final totalRowsAffected = partialResults?.fold<int>(
      0, (sum, result) => sum + result.rowsAffected
    ) ?? 0;

    return BatchQueryResult(
      success: false,
      results: partialResults,
      totalRowsAffected: totalRowsAffected,
      error: error,
      errorCode: errorCode,
      sqlState: sqlState,
      executionTime: executionTime,
      metadata: metadata,
      warnings: warnings,
      queryId: queryId,
      connectionId: connectionId,
      timestamp: DateTime.now(),
    );
  }
}

/// Query result for stored procedure execution
class StoredProcedureResult extends QueryResult<Map<String, dynamic>> {
  const StoredProcedureResult({
    required bool success,
    Map<String, dynamic>? outputParameters,
    int? returnValue,
    List<List<Map<String, dynamic>>>? resultSets,
    int rowsAffected = 0,
    Duration? executionTime,
    String? error,
    int? errorCode,
    String? sqlState,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
    DateTime? timestamp,
  }) : super(
    success: success,
    data: {
      'outputParameters': outputParameters,
      'returnValue': returnValue,
      'resultSets': resultSets,
    },
    rowsAffected: rowsAffected,
    executionTime: executionTime,
    error: error,
    errorCode: errorCode,
    sqlState: sqlState,
    metadata: metadata,
    warnings: warnings,
    queryId: queryId,
    connectionId: connectionId,
    timestamp: timestamp,
  );

  /// Output parameters from the stored procedure
  Map<String, dynamic>? get outputParameters => data?['outputParameters'];

  /// Return value from the stored procedure
  int? get returnValue => data?['returnValue'];

  /// Result sets from the stored procedure
  List<List<Map<String, dynamic>>>? get resultSets => data?['resultSets'];

  /// Creates a successful stored procedure result
  factory StoredProcedureResult.success({
    Map<String, dynamic>? outputParameters,
    int? returnValue,
    List<List<Map<String, dynamic>>>? resultSets,
    int rowsAffected = 0,
    Duration? executionTime,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
  }) {
    return StoredProcedureResult(
      success: true,
      outputParameters: outputParameters,
      returnValue: returnValue,
      resultSets: resultSets,
      rowsAffected: rowsAffected,
      executionTime: executionTime,
      metadata: metadata,
      warnings: warnings,
      queryId: queryId,
      connectionId: connectionId,
      timestamp: DateTime.now(),
    );
  }

  /// Creates a failed stored procedure result
  factory StoredProcedureResult.failure({
    required String error,
    int? errorCode,
    String? sqlState,
    Duration? executionTime,
    Map<String, dynamic>? metadata,
    List<String> warnings = const [],
    String? queryId,
    String? connectionId,
  }) {
    return StoredProcedureResult(
      success: false,
      error: error,
      errorCode: errorCode,
      sqlState: sqlState,
      executionTime: executionTime,
      metadata: metadata,
      warnings: warnings,
      queryId: queryId,
      connectionId: connectionId,
      timestamp: DateTime.now(),
    );
  }
}