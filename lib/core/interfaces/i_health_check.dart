import 'dart:async';

/// Health check result status
enum HealthStatus {
  /// Component is healthy and operational
  healthy,
  
  /// Component is degraded but functional
  degraded,
  
  /// Component is unhealthy but recoverable
  unhealthy,
  
  /// Component is in critical failure state
  critical,
}

/// Detailed health check result
class HealthResult {
  const HealthResult({
    required this.status,
    required this.timestamp,
    required this.responseTime,
    this.details = const {},
    this.recommendations = const [],
    this.score = 1.0,
  });

  final HealthStatus status;
  final DateTime timestamp;
  final Duration responseTime;
  final Map<String, dynamic> details;
  final List<String> recommendations;
  final double score; // 0.0 to 1.0

  /// Create a healthy result
  factory HealthResult.healthy({
    required Duration responseTime,
    Map<String, dynamic> details = const {},
    double score = 1.0,
  }) {
    return HealthResult(
      status: HealthStatus.healthy,
      timestamp: DateTime.now(),
      responseTime: responseTime,
      details: details,
      score: score,
    );
  }

  /// Create a degraded result
  factory HealthResult.degraded({
    required Duration responseTime,
    Map<String, dynamic> details = const {},
    List<String> recommendations = const [],
    double score = 0.7,
  }) {
    return HealthResult(
      status: HealthStatus.degraded,
      timestamp: DateTime.now(),
      responseTime: responseTime,
      details: details,
      recommendations: recommendations,
      score: score,
    );
  }

  /// Create an unhealthy result
  factory HealthResult.unhealthy({
    required Duration responseTime,
    required String reason,
    Map<String, dynamic> details = const {},
    List<String> recommendations = const [],
    double score = 0.3,
  }) {
    return HealthResult(
      status: HealthStatus.unhealthy,
      timestamp: DateTime.now(),
      responseTime: responseTime,
      details: {'reason': reason, ...details},
      recommendations: recommendations,
      score: score,
    );
  }

  /// Create a critical result
  factory HealthResult.critical({
    required Duration responseTime,
    required String reason,
    Map<String, dynamic> details = const {},
    List<String> recommendations = const [],
    double score = 0.0,
  }) {
    return HealthResult(
      status: HealthStatus.critical,
      timestamp: DateTime.now(),
      responseTime: responseTime,
      details: {'reason': reason, ...details},
      recommendations: recommendations,
      score: score,
    );
  }

  /// Create a result from an error
  factory HealthResult.fromError({
    required Object error,
    required Duration responseTime,
    StackTrace? stackTrace,
  }) {
    return HealthResult(
      status: HealthStatus.critical,
      timestamp: DateTime.now(),
      responseTime: responseTime,
      details: {
        'error': error.toString(),
        if (stackTrace != null) 'stackTrace': stackTrace.toString(),
      },
      recommendations: ['Investigate error cause', 'Check dependencies'],
      score: 0.0,
    );
  }

  /// Check if this result indicates the component is operational
  bool get isOperational => 
      status == HealthStatus.healthy || status == HealthStatus.degraded;

  /// Check if this result indicates a failure
  bool get isFailure => 
      status == HealthStatus.unhealthy || status == HealthStatus.critical;

  @override
  String toString() {
    return 'HealthResult(status: $status, responseTime: ${responseTime.inMilliseconds}ms, score: $score)';
  }
}

/// Interface for components that support health checks
abstract interface class IHealthCheck {
  /// Unique identifier for the health check
  String get healthCheckId;
  
  /// Human-readable name for the health check
  String get healthCheckName;
  
  /// Perform a health check
  /// Should complete within a reasonable timeout (e.g., 5 seconds)
  Future<HealthResult> performHealthCheck();
  
  /// Get the recommended health check interval
  Duration get healthCheckInterval;
  
  /// Check if the component supports continuous health monitoring
  bool get supportsContinuousMonitoring;
  
  /// Start continuous health monitoring (if supported)
  /// Returns a stream of health results
  Stream<HealthResult>? startContinuousMonitoring();
  
  /// Stop continuous health monitoring
  Future<void> stopContinuousMonitoring();
}

/// Aggregated health information for multiple components
class SystemHealthSummary {
  const SystemHealthSummary({
    required this.overallStatus,
    required this.overallScore,
    required this.componentResults,
    required this.timestamp,
    this.recommendations = const [],
  });

  final HealthStatus overallStatus;
  final double overallScore;
  final Map<String, HealthResult> componentResults;
  final DateTime timestamp;
  final List<String> recommendations;

  /// Create a summary from component results
  factory SystemHealthSummary.fromResults(
    Map<String, HealthResult> results,
  ) {
    if (results.isEmpty) {
      return SystemHealthSummary(
        overallStatus: HealthStatus.critical,
        overallScore: 0.0,
        componentResults: results,
        timestamp: DateTime.now(),
        recommendations: ['No components registered'],
      );
    }

    // Calculate overall score as weighted average
    final totalScore = results.values
        .map((r) => r.score)
        .reduce((a, b) => a + b);
    final averageScore = totalScore / results.length;

    // Determine overall status
    HealthStatus overallStatus;
    if (results.values.any((r) => r.status == HealthStatus.critical)) {
      overallStatus = HealthStatus.critical;
    } else if (results.values.any((r) => r.status == HealthStatus.unhealthy)) {
      overallStatus = HealthStatus.unhealthy;
    } else if (results.values.any((r) => r.status == HealthStatus.degraded)) {
      overallStatus = HealthStatus.degraded;
    } else {
      overallStatus = HealthStatus.healthy;
    }

    // Collect recommendations
    final recommendations = results.values
        .expand((r) => r.recommendations)
        .toSet()
        .toList();

    return SystemHealthSummary(
      overallStatus: overallStatus,
      overallScore: averageScore,
      componentResults: results,
      timestamp: DateTime.now(),
      recommendations: recommendations,
    );
  }

  /// Get components by health status
  List<String> getComponentsByStatus(HealthStatus status) {
    return componentResults.entries
        .where((entry) => entry.value.status == status)
        .map((entry) => entry.key)
        .toList();
  }

  /// Get the worst performing components
  List<String> getWorstComponents([int count = 5]) {
    final sortedEntries = componentResults.entries.toList()
      ..sort((a, b) => a.value.score.compareTo(b.value.score));
    
    return sortedEntries
        .take(count)
        .map((entry) => entry.key)
        .toList();
  }

  @override
  String toString() {
    final healthyCount = getComponentsByStatus(HealthStatus.healthy).length;
    final degradedCount = getComponentsByStatus(HealthStatus.degraded).length;
    final unhealthyCount = getComponentsByStatus(HealthStatus.unhealthy).length;
    final criticalCount = getComponentsByStatus(HealthStatus.critical).length;
    
    return 'SystemHealthSummary(status: $overallStatus, score: ${overallScore.toStringAsFixed(2)}, '
           'components: ${componentResults.length} total '
           '($healthyCount healthy, $degradedCount degraded, $unhealthyCount unhealthy, $criticalCount critical))';
  }
}

/// Health check configuration
class HealthCheckConfig {
  const HealthCheckConfig({
    this.interval = const Duration(seconds: 30),
    this.timeout = const Duration(seconds: 5),
    this.retryCount = 3,
    this.retryInterval = const Duration(seconds: 1),
    this.enableContinuousMonitoring = true,
    this.healthThreshold = 0.7,
    this.criticalThreshold = 0.3,
  });

  final Duration interval;
  final Duration timeout;
  final int retryCount;
  final Duration retryInterval;
  final bool enableContinuousMonitoring;
  final double healthThreshold; // Below this is considered unhealthy
  final double criticalThreshold; // Below this is considered critical

  /// Create configuration for critical components
  factory HealthCheckConfig.critical() {
    return const HealthCheckConfig(
      interval: Duration(seconds: 10),
      timeout: Duration(seconds: 3),
      retryCount: 5,
      retryInterval: Duration(milliseconds: 500),
      enableContinuousMonitoring: true,
      healthThreshold: 0.8,
      criticalThreshold: 0.5,
    );
  }

  /// Create configuration for high priority components
  factory HealthCheckConfig.high() {
    return const HealthCheckConfig(
      interval: Duration(seconds: 20),
      timeout: Duration(seconds: 5),
      retryCount: 3,
      retryInterval: Duration(seconds: 1),
      enableContinuousMonitoring: true,
      healthThreshold: 0.7,
      criticalThreshold: 0.3,
    );
  }

  /// Create configuration for normal components
  factory HealthCheckConfig.normal() {
    return const HealthCheckConfig(
      interval: Duration(seconds: 60),
      timeout: Duration(seconds: 10),
      retryCount: 2,
      retryInterval: Duration(seconds: 2),
      enableContinuousMonitoring: false,
      healthThreshold: 0.6,
      criticalThreshold: 0.2,
    );
  }

  /// Create configuration for low priority components
  factory HealthCheckConfig.low() {
    return const HealthCheckConfig(
      interval: Duration(minutes: 5),
      timeout: Duration(seconds: 15),
      retryCount: 1,
      retryInterval: Duration(seconds: 5),
      enableContinuousMonitoring: false,
      healthThreshold: 0.5,
      criticalThreshold: 0.1,
    );
  }
}