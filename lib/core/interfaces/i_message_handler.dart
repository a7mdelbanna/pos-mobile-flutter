import 'dart:async';

/// Message types supported by the system
enum MessageType {
  /// Command to perform an action
  command,
  
  /// Request for information
  query,
  
  /// Event notification
  event,
  
  /// Response to a request
  response,
  
  /// System control messages
  system,
  
  /// Health check messages
  health,
  
  /// Error notifications
  error,
}

/// Message priority levels
enum MessagePriority {
  /// Critical system messages
  critical(4),
  
  /// High priority messages
  high(3),
  
  /// Normal priority messages
  normal(2),
  
  /// Low priority messages
  low(1);

  const MessagePriority(this.value);
  final int value;
}

/// Represents a message in the system
class Message {
  const Message({
    required this.id,
    required this.type,
    required this.topic,
    required this.data,
    required this.timestamp,
    this.correlationId,
    this.replyTo,
    this.senderId,
    this.priority = MessagePriority.normal,
    this.ttl,
    this.retryCount = 0,
    this.headers = const {},
  });

  final String id;
  final MessageType type;
  final String topic;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final String? correlationId;
  final String? replyTo;
  final String? senderId;
  final MessagePriority priority;
  final Duration? ttl;
  final int retryCount;
  final Map<String, String> headers;

  /// Check if message has expired
  bool get isExpired {
    if (ttl == null) return false;
    return DateTime.now().difference(timestamp) > ttl!;
  }

  /// Create a copy with updated values
  Message copyWith({
    String? id,
    MessageType? type,
    String? topic,
    Map<String, dynamic>? data,
    DateTime? timestamp,
    String? correlationId,
    String? replyTo,
    String? senderId,
    MessagePriority? priority,
    Duration? ttl,
    int? retryCount,
    Map<String, String>? headers,
  }) {
    return Message(
      id: id ?? this.id,
      type: type ?? this.type,
      topic: topic ?? this.topic,
      data: data ?? this.data,
      timestamp: timestamp ?? this.timestamp,
      correlationId: correlationId ?? this.correlationId,
      replyTo: replyTo ?? this.replyTo,
      senderId: senderId ?? this.senderId,
      priority: priority ?? this.priority,
      ttl: ttl ?? this.ttl,
      retryCount: retryCount ?? this.retryCount,
      headers: headers ?? this.headers,
    );
  }

  @override
  String toString() {
    return 'Message(id: $id, type: $type, topic: $topic, priority: $priority)';
  }
}

/// Interface for handling messages
abstract interface class IMessageHandler {
  /// Get the topics this handler is interested in
  List<String> get subscribedTopics;
  
  /// Handle an incoming message
  /// Returns null if message was handled successfully
  /// Returns error information if handling failed
  Future<String?> handleMessage(Message message);
  
  /// Check if this handler can process the given topic
  bool canHandle(String topic);
  
  /// Get priority for handling messages of a specific topic
  int getPriorityFor(String topic);
}

/// Interface for message filtering
abstract interface class IMessageFilter {
  /// Check if a message should be processed
  bool shouldProcess(Message message);
  
  /// Get filter description for debugging
  String get description;
}

/// Built-in message filters
class TopicFilter implements IMessageFilter {
  const TopicFilter(this.allowedTopics);
  
  final Set<String> allowedTopics;
  
  @override
  bool shouldProcess(Message message) => allowedTopics.contains(message.topic);
  
  @override
  String get description => 'TopicFilter(${allowedTopics.join(', ')})';
}

class PriorityFilter implements IMessageFilter {
  const PriorityFilter(this.minPriority);
  
  final MessagePriority minPriority;
  
  @override
  bool shouldProcess(Message message) => 
      message.priority.value >= minPriority.value;
  
  @override
  String get description => 'PriorityFilter(>= $minPriority)';
}

class SenderFilter implements IMessageFilter {
  const SenderFilter(this.allowedSenders);
  
  final Set<String> allowedSenders;
  
  @override
  bool shouldProcess(Message message) => 
      message.senderId != null && allowedSenders.contains(message.senderId);
  
  @override
  String get description => 'SenderFilter(${allowedSenders.join(', ')})';
}

class ExpiryFilter implements IMessageFilter {
  const ExpiryFilter();
  
  @override
  bool shouldProcess(Message message) => !message.isExpired;
  
  @override
  String get description => 'ExpiryFilter()';
}

/// Composite filter that combines multiple filters
class CompositeFilter implements IMessageFilter {
  const CompositeFilter(this.filters, {this.requireAll = true});
  
  final List<IMessageFilter> filters;
  final bool requireAll; // true = AND, false = OR
  
  @override
  bool shouldProcess(Message message) {
    if (filters.isEmpty) return true;
    
    if (requireAll) {
      return filters.every((filter) => filter.shouldProcess(message));
    } else {
      return filters.any((filter) => filter.shouldProcess(message));
    }
  }
  
  @override
  String get description {
    final operator = requireAll ? 'AND' : 'OR';
    final descriptions = filters.map((f) => f.description).join(' $operator ');
    return 'CompositeFilter($descriptions)';
  }
}