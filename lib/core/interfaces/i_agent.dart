import 'dart:async';
import '../agents/agent_state.dart';

/// Core interface that all agents must implement
abstract interface class IAgent {
  /// Unique identifier for this agent
  String get agentId;
  
  /// Human-readable name for this agent
  String get agentName;
  
  /// Type of agent (for categorization)
  String get agentType;
  
  /// Current state of the agent
  AgentState get currentState;
  
  /// Priority level of this agent
  AgentPriority get priority;
  
  /// List of agent IDs this agent depends on
  List<String> get dependencies;
  
  /// Stream of state changes
  Stream<AgentState> get stateStream;
  
  /// Initialize the agent
  /// Returns true if initialization was successful
  Future<bool> initialize();
  
  /// Start the agent operations
  /// Should only be called after successful initialization
  Future<void> start();
  
  /// Stop the agent operations gracefully
  /// Agent can be restarted after stopping
  Future<void> stop();
  
  /// Dispose of the agent and clean up resources
  /// Agent cannot be used after disposal
  Future<void> dispose();
  
  /// Restart the agent (stop -> initialize -> start)
  Future<bool> restart();
  
  /// Check if the agent can handle a specific message type
  bool canHandle(String messageType);
  
  /// Process a message and return a response
  Future<Map<String, dynamic>?> handleMessage(
    String messageType,
    Map<String, dynamic> data,
    {String? correlationId}
  );
}