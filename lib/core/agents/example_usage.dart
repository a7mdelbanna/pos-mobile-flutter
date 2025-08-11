import 'dart:async';
import 'package:logger/logger.dart';

import 'agents.dart';
import 'example_agent.dart';

/// Example usage of the Master Orchestrator Agent system
class OrchestratorExample {
  static final Logger _logger = Logger();

  /// Initialize and demonstrate the orchestrator system
  static Future<void> run() async {
    _logger.i('Starting Orchestrator Example...');
    
    try {
      // Step 1: Initialize the service locator
      await _initializeServiceLocator();
      
      // Step 2: Register agents
      await _registerAgents();
      
      // Step 3: Demonstrate messaging
      await _demonstrateMessaging();
      
      // Step 4: Demonstrate health monitoring
      await _demonstrateHealthMonitoring();
      
      // Step 5: Demonstrate failure handling
      await _demonstrateFailureHandling();
      
      // Step 6: Demonstrate system restart
      await _demonstrateSystemRestart();
      
    } catch (e, stackTrace) {
      _logger.e('Example failed', error: e, stackTrace: stackTrace);
    } finally {
      // Cleanup
      await _cleanup();
    }
  }

  static Future<void> _initializeServiceLocator() async {
    _logger.i('Initializing Service Locator...');
    
    await serviceLocator.initialize(
      config: const ServiceLocatorConfig(
        enableLogging: true,
        logLevel: Level.info,
        enableHealthChecks: true,
        healthCheckInterval: Duration(seconds: 30),
        allowOverrides: false,
        enableAsyncInitialization: true,
      ),
    );
    
    _logger.i('Service Locator initialized successfully');
  }

  static Future<void> _registerAgents() async {
    _logger.i('Registering agents...');
    
    // Register database agent (no dependencies)
    final dbSuccess = await serviceLocator.registerAgent<DatabaseAgent>(
      () => DatabaseAgent(messageBus: serviceLocator.get<MessageBus>()),
      tags: {'category': 'infrastructure'},
    );
    
    _logger.i('Database agent registration: ${dbSuccess ? 'success' : 'failed'}');
    
    // Register UI agent (depends on database)
    final uiSuccess = await serviceLocator.registerAgent<UIAgent>(
      () => UIAgent(messageBus: serviceLocator.get<MessageBus>()),
      dependencies: [DatabaseAgent],
      tags: {'category': 'presentation'},
    );
    
    _logger.i('UI agent registration: ${uiSuccess ? 'success' : 'failed'}');
    
    // Wait for agents to be initialized
    await Future.delayed(const Duration(seconds: 3));
    
    final orchestrator = serviceLocator.get<MasterOrchestratorAgent>();
    final registry = orchestrator.registry;
    
    _logger.i('Agent registry has ${registry.length} agents:');
    for (final entry in registry.values) {
      _logger.i('  - ${entry.agentType}: ${entry.state.status.name}');
    }
  }

  static Future<void> _demonstrateMessaging() async {
    _logger.i('Demonstrating messaging...');
    
    final messageBus = serviceLocator.get<MessageBus>();
    
    // Send a database query message
    await messageBus.publish(
      topic: 'database.query',
      data: {
        'query': 'SELECT * FROM products WHERE active = true',
        'limit': 10,
      },
      type: MessageType.query,
      priority: MessagePriority.high,
    );
    
    // Send a UI render message
    await messageBus.publish(
      topic: 'ui.render',
      data: {
        'component': 'ProductList',
        'props': {'showImages': true},
      },
      type: MessageType.command,
      priority: MessagePriority.normal,
    );
    
    // Send a request and wait for response
    final response = await messageBus.request(
      topic: 'database.query',
      data: {'query': 'SELECT COUNT(*) FROM products'},
      priority: MessagePriority.high,
      timeout: const Duration(seconds: 5),
    );
    
    if (response != null) {
      _logger.i('Database query response: ${response.data}');
    } else {
      _logger.w('Database query timed out');
    }
    
    // Wait for messages to be processed
    await Future.delayed(const Duration(seconds: 2));
    
    // Show message bus stats
    final stats = messageBus.stats;
    _logger.i('Message bus stats: $stats');
  }

  static Future<void> _demonstrateHealthMonitoring() async {
    _logger.i('Demonstrating health monitoring...');
    
    final orchestrator = serviceLocator.get<MasterOrchestratorAgent>();
    
    // Get system health summary
    final healthSummary = await orchestrator.getSystemHealthSummary();
    
    _logger.i('System Health Summary:');
    _logger.i('  Overall Status: ${healthSummary.overallStatus.name}');
    _logger.i('  Overall Score: ${healthSummary.overallScore.toStringAsFixed(2)}');
    _logger.i('  Components: ${healthSummary.componentResults.length}');
    
    for (final entry in healthSummary.componentResults.entries) {
      final result = entry.value;
      _logger.i('  - ${entry.key}: ${result.status.name} '
               '(score: ${result.score.toStringAsFixed(2)}, '
               'response: ${result.responseTime.inMilliseconds}ms)');
    }
    
    if (healthSummary.recommendations.isNotEmpty) {
      _logger.i('  Recommendations:');
      for (final recommendation in healthSummary.recommendations) {
        _logger.i('    * $recommendation');
      }
    }
    
    // Get service locator health
    final serviceHealth = await serviceLocator.getSystemHealth();
    _logger.i('Service Health: $serviceHealth');
  }

  static Future<void> _demonstrateFailureHandling() async {
    _logger.i('Demonstrating failure handling...');
    
    final messageBus = serviceLocator.get<MessageBus>();
    
    // Send invalid messages to trigger failures
    try {
      await messageBus.publish(
        topic: 'database.query',
        data: {}, // Missing required 'query' field
        type: MessageType.query,
        priority: MessagePriority.high,
      );
      
      await Future.delayed(const Duration(seconds: 1));
      
      await messageBus.publish(
        topic: 'unknown.topic',
        data: {'test': 'data'},
        type: MessageType.command,
      );
      
    } catch (e) {
      _logger.w('Expected error occurred: $e');
    }
    
    // Wait for error handling
    await Future.delayed(const Duration(seconds: 2));
    
    // Check dead letter queue
    final deadLetters = messageBus.deadLetterQueue;
    if (deadLetters.isNotEmpty) {
      _logger.i('Dead letter queue has ${deadLetters.length} messages:');
      for (final entry in deadLetters) {
        _logger.i('  - Message ${entry.message.id}: ${entry.error}');
      }
    }
    
    // Show updated stats
    final stats = messageBus.stats;
    _logger.i('Message bus stats after failures: $stats');
  }

  static Future<void> _demonstrateSystemRestart() async {
    _logger.i('Demonstrating system restart...');
    
    final orchestrator = serviceLocator.get<MasterOrchestratorAgent>();
    
    // Get initial state
    final initialRegistry = orchestrator.registry;
    _logger.i('Before restart - Agents: ${initialRegistry.length}');
    
    // Perform system restart
    await orchestrator.restartAllAgents();
    
    // Wait for restart to complete
    await Future.delayed(const Duration(seconds: 5));
    
    // Get final state
    final finalRegistry = orchestrator.registry;
    _logger.i('After restart - Agents: ${finalRegistry.length}');
    
    for (final entry in finalRegistry.values) {
      _logger.i('  - ${entry.agentType}: ${entry.state.status.name}');
    }
  }

  static Future<void> _cleanup() async {
    _logger.i('Cleaning up...');
    
    try {
      // Dispose the service locator (this will clean up everything)
      await serviceLocator.dispose();
      _logger.i('Cleanup completed successfully');
    } catch (e, stackTrace) {
      _logger.e('Error during cleanup', error: e, stackTrace: stackTrace);
    }
  }
}

/// Real-world usage example for a POS application
class POSAgentSystem {
  static final Logger _logger = Logger();
  
  /// Initialize the POS agent system
  static Future<void> initialize() async {
    _logger.i('Initializing POS Agent System...');
    
    // Initialize service locator
    await serviceLocator.initialize(
      config: const ServiceLocatorConfig(
        enableLogging: true,
        logLevel: Level.info,
        enableHealthChecks: true,
        healthCheckInterval: Duration(seconds: 15), // More frequent for POS
      ),
    );
    
    // Register POS-specific agents in dependency order
    await _registerPOSAgents();
    
    // Set up event listeners
    _setupEventListeners();
    
    _logger.i('POS Agent System initialized successfully');
  }
  
  static Future<void> _registerPOSAgents() async {
    final messageBus = serviceLocator.get<MessageBus>();
    
    // 1. Database Agent (foundation)
    await serviceLocator.registerAgent<DatabaseAgent>(
      () => DatabaseAgent(messageBus: messageBus),
      tags: {'category': 'infrastructure', 'critical': true},
    );
    
    // 2. UI Agent (depends on database)
    await serviceLocator.registerAgent<UIAgent>(
      () => UIAgent(messageBus: messageBus),
      dependencies: [DatabaseAgent],
      tags: {'category': 'presentation'},
    );
    
    // In a real POS system, you would register additional agents like:
    // - PaymentAgent (handles payment processing)
    // - InventoryAgent (manages inventory)
    // - ReceiptAgent (handles receipt generation)
    // - SyncAgent (handles data synchronization)
    // - SecurityAgent (handles authentication/authorization)
    
    _logger.i('POS agents registered successfully');
  }
  
  static void _setupEventListeners() {
    final orchestrator = serviceLocator.get<MasterOrchestratorAgent>();
    
    // Listen to registry changes
    orchestrator.registryStream.listen((registry) {
      final activeAgents = registry.values.where((e) => e.state.isActive).length;
      final totalAgents = registry.length;
      _logger.d('Agent status update: $activeAgents/$totalAgents active');
    });
    
    // Listen to system metrics
    orchestrator.metricsStream.listen((metrics) {
      _logger.d('System metrics: $metrics');
      
      // In a real app, you might update UI indicators here
      if (metrics.averageHealthScore < 0.7) {
        _logger.w('System health degraded: ${metrics.averageHealthScore}');
        // Trigger alerts or UI notifications
      }
    });
  }
  
  /// Process a POS transaction
  static Future<Map<String, dynamic>> processTransaction(Map<String, dynamic> transactionData) async {
    final messageBus = serviceLocator.get<MessageBus>();
    
    try {
      _logger.i('Processing transaction: ${transactionData['transactionId']}');
      
      // Step 1: Validate inventory
      final inventoryCheck = await messageBus.request(
        topic: 'database.query',
        data: {
          'query': 'SELECT quantity FROM inventory WHERE product_id = ?',
          'params': [transactionData['productId']],
        },
        timeout: const Duration(seconds: 3),
      );
      
      if (inventoryCheck == null) {
        throw Exception('Inventory check failed');
      }
      
      // Step 2: Process payment (would be handled by PaymentAgent in real system)
      final paymentResult = await messageBus.request(
        topic: 'database.insert',
        data: {
          'table': 'transactions',
          'values': transactionData,
        },
        timeout: const Duration(seconds: 5),
      );
      
      if (paymentResult == null) {
        throw Exception('Payment processing failed');
      }
      
      // Step 3: Update UI
      await messageBus.publish(
        topic: 'ui.update',
        data: {
          'component': 'TransactionStatus',
          'data': {'status': 'completed', 'transactionId': transactionData['transactionId']},
        },
        type: MessageType.event,
        priority: MessagePriority.high,
      );
      
      return {
        'success': true,
        'transactionId': transactionData['transactionId'],
        'message': 'Transaction processed successfully',
      };
      
    } catch (e, stackTrace) {
      _logger.e('Transaction failed', error: e, stackTrace: stackTrace);
      
      return {
        'success': false,
        'error': e.toString(),
        'transactionId': transactionData['transactionId'],
      };
    }
  }
  
  /// Get system status for POS dashboard
  static Future<Map<String, dynamic>> getSystemStatus() async {
    final orchestrator = serviceLocator.get<MasterOrchestratorAgent>();
    final healthSummary = await orchestrator.getSystemHealthSummary();
    final serviceHealth = await serviceLocator.getSystemHealth();
    
    return {
      'timestamp': DateTime.now().toIso8601String(),
      'overallHealth': healthSummary.overallStatus.name,
      'healthScore': healthSummary.overallScore,
      'agents': {
        'total': serviceHealth['servicesRegistered'],
        'healthy': serviceHealth['servicesHealthy'],
        'active': orchestrator.systemMetrics.activeAgents,
      },
      'performance': {
        'messagesPerSecond': orchestrator.systemMetrics.messagesPerSecond,
        'averageResponseTime': orchestrator.systemMetrics.averageResponseTime,
        'uptime': orchestrator.systemMetrics.systemUptime.inMinutes,
      },
      'recommendations': healthSummary.recommendations,
    };
  }
  
  /// Graceful shutdown
  static Future<void> shutdown() async {
    _logger.i('Shutting down POS Agent System...');
    
    try {
      final orchestrator = serviceLocator.get<MasterOrchestratorAgent>();
      
      // Send shutdown notification
      final messageBus = serviceLocator.get<MessageBus>();
      await messageBus.broadcast(
        data: {'message': 'System shutdown initiated'},
        type: MessageType.system,
        priority: MessagePriority.critical,
      );
      
      // Wait for messages to be processed
      await Future.delayed(const Duration(seconds: 2));
      
      // Dispose service locator
      await serviceLocator.dispose();
      
      _logger.i('POS Agent System shutdown completed');
      
    } catch (e, stackTrace) {
      _logger.e('Error during shutdown', error: e, stackTrace: stackTrace);
    }
  }
}