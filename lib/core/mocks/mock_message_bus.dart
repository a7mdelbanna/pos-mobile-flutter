import 'dart:async';
import 'package:logger/logger.dart';

import '../services/message_bus.dart';

/// Mock message bus for demo purposes
class MockMessageBus implements MessageBus {
  MockMessageBus({
    MessageBusConfig? config,
    Logger? logger,
  }) : _config = config ?? const MessageBusConfig(),
       _logger = logger ?? Logger();

  final MessageBusConfig _config;
  final Logger _logger;

  final Map<String, StreamController<Message>> _topicControllers = {};
  final Map<String, StreamController<Message>> _queueControllers = {};
  final List<Message> _messageHistory = [];
  
  bool _isInitialized = false;
  bool _isDisposed = false;
  
  // Mock statistics
  int _messagesSent = 0;
  int _messagesReceived = 0;
  int _messagesProcessed = 0;
  int _messagesFailed = 0;

  @override
  MessageBusConfig get config => _config;

  @override
  MessageBusStats get stats => MessageBusStats(
    messagesSent: _messagesSent,
    messagesReceived: _messagesReceived,
    messagesProcessed: _messagesProcessed,
    messagesFailed: _messagesFailed,
    queueDepth: _queueControllers.values.fold(0, (sum, controller) => sum + 1),
    uptime: DateTime.now().difference(_initTime ?? DateTime.now()),
  );

  DateTime? _initTime;

  @override
  Future<void> initialize() async {
    if (_isInitialized) return;

    _logger.i('Initializing MockMessageBus');
    
    // Simulate initialization delay
    await Future.delayed(const Duration(milliseconds: 300));
    
    _initTime = DateTime.now();
    _isInitialized = true;
    
    _logger.i('MockMessageBus initialized successfully');
  }

  @override
  Future<bool> publish(
    String topic,
    Map<String, dynamic> payload, {
    MessagePriority priority = MessagePriority.normal,
    Map<String, String>? headers,
    Duration? expiry,
  }) async {
    try {
      if (_isDisposed) return false;

      final message = Message(
        id: 'mock_msg_${DateTime.now().millisecondsSinceEpoch}_${_messagesSent}',
        topic: topic,
        payload: payload,
        priority: priority,
        headers: headers ?? {},
        timestamp: DateTime.now(),
        expiry: expiry != null ? DateTime.now().add(expiry) : null,
      );

      _logger.d('Mock publish to topic "$topic": ${payload.toString()}');

      // Simulate message processing delay
      await Future.delayed(Duration(milliseconds: priority.processingDelay));

      // Add to history
      _messageHistory.add(message);
      if (_messageHistory.length > 1000) {
        _messageHistory.removeAt(0); // Keep only last 1000 messages
      }

      // Deliver to topic subscribers
      if (_topicControllers.containsKey(topic)) {
        _topicControllers[topic]!.add(message);
      }

      _messagesSent++;
      _messagesProcessed++;

      _logger.d('Mock message published successfully to topic: $topic');
      return true;

    } catch (e, stackTrace) {
      _logger.e('Mock publish error', error: e, stackTrace: stackTrace);
      _messagesFailed++;
      return false;
    }
  }

  @override
  Stream<Message> subscribe(String topic) {
    if (_isDisposed) {
      return Stream.empty();
    }

    if (!_topicControllers.containsKey(topic)) {
      _topicControllers[topic] = StreamController<Message>.broadcast();
    }

    _logger.d('Mock subscription to topic: $topic');
    return _topicControllers[topic]!.stream;
  }

  @override
  Future<void> unsubscribe(String topic) async {
    try {
      if (_topicControllers.containsKey(topic)) {
        await _topicControllers[topic]!.close();
        _topicControllers.remove(topic);
        _logger.d('Mock unsubscribe from topic: $topic');
      }
    } catch (e) {
      _logger.e('Mock unsubscribe error: $e');
    }
  }

  @override
  Future<bool> sendToQueue(
    String queueName,
    Map<String, dynamic> payload, {
    MessagePriority priority = MessagePriority.normal,
    Map<String, String>? headers,
    Duration? expiry,
  }) async {
    try {
      if (_isDisposed) return false;

      final message = Message(
        id: 'mock_queue_msg_${DateTime.now().millisecondsSinceEpoch}_${_messagesSent}',
        topic: queueName,
        payload: payload,
        priority: priority,
        headers: headers ?? {},
        timestamp: DateTime.now(),
        expiry: expiry != null ? DateTime.now().add(expiry) : null,
      );

      _logger.d('Mock send to queue "$queueName": ${payload.toString()}');

      // Simulate queue processing delay
      await Future.delayed(Duration(milliseconds: priority.processingDelay));

      // Add to history
      _messageHistory.add(message);

      // Deliver to queue consumers
      if (_queueControllers.containsKey(queueName)) {
        _queueControllers[queueName]!.add(message);
      }

      _messagesSent++;
      _messagesProcessed++;

      _logger.d('Mock message sent successfully to queue: $queueName');
      return true;

    } catch (e, stackTrace) {
      _logger.e('Mock send to queue error', error: e, stackTrace: stackTrace);
      _messagesFailed++;
      return false;
    }
  }

  @override
  Stream<Message> consumeFromQueue(String queueName) {
    if (_isDisposed) {
      return Stream.empty();
    }

    if (!_queueControllers.containsKey(queueName)) {
      _queueControllers[queueName] = StreamController<Message>.broadcast();
    }

    _logger.d('Mock consume from queue: $queueName');
    return _queueControllers[queueName]!.stream;
  }

  @override
  Future<Message?> sendRequest(
    String topic,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 30),
    Map<String, String>? headers,
  }) async {
    try {
      if (_isDisposed) return null;

      _logger.d('Mock request to topic "$topic": ${payload.toString()}');

      // Simulate request processing
      await Future.delayed(const Duration(milliseconds: 200));

      // Create mock response
      final response = Message(
        id: 'mock_response_${DateTime.now().millisecondsSinceEpoch}',
        topic: '${topic}_response',
        payload: {
          'status': 'success',
          'data': {'mock': true, 'original_payload': payload},
          'timestamp': DateTime.now().toIso8601String(),
        },
        priority: MessagePriority.normal,
        headers: {'response_to': topic, ...?headers},
        timestamp: DateTime.now(),
      );

      _messagesSent++;
      _messagesReceived++;
      _messagesProcessed++;

      _logger.d('Mock request processed successfully');
      return response;

    } catch (e, stackTrace) {
      _logger.e('Mock request error', error: e, stackTrace: stackTrace);
      _messagesFailed++;
      return null;
    }
  }

  @override
  void handleRequest(
    String topic,
    Future<Map<String, dynamic>> Function(Message request) handler,
  ) {
    _logger.d('Mock request handler registered for topic: $topic');

    // Subscribe to the topic and handle requests
    subscribe(topic).listen((message) async {
      try {
        _logger.d('Mock handling request: ${message.id}');
        
        final response = await handler(message);
        
        // In a real implementation, we would send the response back
        // For mock purposes, we just log it
        _logger.d('Mock request handled successfully: $response');
        
      } catch (e, stackTrace) {
        _logger.e('Mock request handler error', error: e, stackTrace: stackTrace);
        _messagesFailed++;
      }
    });
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;

    _logger.i('Disposing MockMessageBus');

    try {
      // Close all topic controllers
      for (final controller in _topicControllers.values) {
        await controller.close();
      }
      _topicControllers.clear();

      // Close all queue controllers
      for (final controller in _queueControllers.values) {
        await controller.close();
      }
      _queueControllers.clear();

      // Clear message history
      _messageHistory.clear();

      _isDisposed = true;
      _logger.i('MockMessageBus disposed successfully');

    } catch (e, stackTrace) {
      _logger.e('MockMessageBus dispose error', error: e, stackTrace: stackTrace);
    }
  }

  // Additional mock-specific methods

  /// Get mock message history for testing/debugging
  List<Message> getMessageHistory({String? topic}) {
    if (topic != null) {
      return _messageHistory.where((m) => m.topic == topic).toList();
    }
    return List.from(_messageHistory);
  }

  /// Simulate message bus health check
  Future<bool> healthCheck() async {
    await Future.delayed(const Duration(milliseconds: 50));
    return !_isDisposed && _isInitialized;
  }

  /// Clear all mock data (useful for testing)
  void clearAll() {
    _messageHistory.clear();
    _messagesSent = 0;
    _messagesReceived = 0;
    _messagesProcessed = 0;
    _messagesFailed = 0;
    _logger.d('Mock message bus data cleared');
  }

  /// Simulate network latency for testing
  Future<void> simulateLatency([Duration? delay]) async {
    delay ??= Duration(milliseconds: 50 + DateTime.now().millisecond % 100);
    await Future.delayed(delay);
  }
}

extension on MessagePriority {
  int get processingDelay {
    switch (this) {
      case MessagePriority.critical:
        return 10;
      case MessagePriority.high:
        return 25;
      case MessagePriority.normal:
        return 50;
      case MessagePriority.low:
        return 100;
    }
  }
}