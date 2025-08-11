import 'dart:async';
import 'dart:collection';
import 'package:rxdart/rxdart.dart';
import 'package:uuid/uuid.dart';
import 'package:logger/logger.dart';

import '../interfaces/i_message_handler.dart';

/// Statistics for message bus operations
class MessageBusStats {
  MessageBusStats({
    this.totalMessagesSent = 0,
    this.totalMessagesReceived = 0,
    this.totalMessagesProcessed = 0,
    this.totalMessagesFailed = 0,
    this.averageProcessingTime = 0.0,
    this.activeSubscriptions = 0,
    this.queuedMessages = 0,
  });

  int totalMessagesSent;
  int totalMessagesReceived;
  int totalMessagesProcessed;
  int totalMessagesFailed;
  double averageProcessingTime; // in milliseconds
  int activeSubscriptions;
  int queuedMessages;

  Map<String, dynamic> toMap() {
    return {
      'totalMessagesSent': totalMessagesSent,
      'totalMessagesReceived': totalMessagesReceived,
      'totalMessagesProcessed': totalMessagesProcessed,
      'totalMessagesFailed': totalMessagesFailed,
      'averageProcessingTime': averageProcessingTime,
      'activeSubscriptions': activeSubscriptions,
      'queuedMessages': queuedMessages,
    };
  }

  @override
  String toString() {
    return 'MessageBusStats(sent: $totalMessagesSent, received: $totalMessagesReceived, '
           'processed: $totalMessagesProcessed, failed: $totalMessagesFailed, '
           'avgTime: ${averageProcessingTime.toStringAsFixed(2)}ms, '
           'subs: $activeSubscriptions, queued: $queuedMessages)';
  }
}

/// Subscription information
class Subscription {
  Subscription({
    required this.id,
    required this.topic,
    required this.handler,
    required this.filter,
    required this.priority,
    required this.createdAt,
  });

  final String id;
  final String topic;
  final IMessageHandler handler;
  final IMessageFilter? filter;
  final int priority;
  final DateTime createdAt;
  
  bool _isActive = true;
  bool get isActive => _isActive;
  
  void cancel() {
    _isActive = false;
  }
}

/// Dead letter queue entry
class DeadLetterEntry {
  const DeadLetterEntry({
    required this.message,
    required this.error,
    required this.timestamp,
    required this.retryCount,
  });

  final Message message;
  final String error;
  final DateTime timestamp;
  final int retryCount;
}

/// Configuration for the message bus
class MessageBusConfig {
  const MessageBusConfig({
    this.maxRetries = 3,
    this.retryDelay = const Duration(milliseconds: 1000),
    this.maxQueueSize = 10000,
    this.messageTimeout = const Duration(minutes: 5),
    this.enableDeadLetterQueue = true,
    this.deadLetterQueueMaxSize = 1000,
    this.processingTimeout = const Duration(seconds: 30),
    this.enableMetrics = true,
    this.logLevel = Level.info,
  });

  final int maxRetries;
  final Duration retryDelay;
  final int maxQueueSize;
  final Duration messageTimeout;
  final bool enableDeadLetterQueue;
  final int deadLetterQueueMaxSize;
  final Duration processingTimeout;
  final bool enableMetrics;
  final Level logLevel;
}

/// High-performance message bus with type-safe messaging
class MessageBus {
  MessageBus({
    MessageBusConfig? config,
    Logger? logger,
  }) : _config = config ?? const MessageBusConfig(),
       _logger = logger ?? Logger() {
    _initialize();
  }

  final MessageBusConfig _config;
  final Logger _logger;
  final Uuid _uuid = const Uuid();
  
  // Core streams and controllers
  final PublishSubject<Message> _messageController = PublishSubject<Message>();
  final BehaviorSubject<MessageBusStats> _statsController = 
      BehaviorSubject<MessageBusStats>.seeded(MessageBusStats());
  
  // Internal state
  final Map<String, List<Subscription>> _subscriptions = <String, List<Subscription>>{};
  final Map<String, Completer<Message?>> _pendingRequests = <String, Completer<Message?>>{};
  final Queue<Message> _messageQueue = Queue<Message>();
  final Queue<DeadLetterEntry> _deadLetterQueue = Queue<DeadLetterEntry>();
  
  late final StreamSubscription _messageStreamSubscription;
  Timer? _statsTimer;
  Timer? _cleanupTimer;
  bool _isDisposed = false;

  MessageBusStats get stats => _statsController.value;
  Stream<MessageBusStats> get statsStream => _statsController.stream;
  Stream<Message> get messageStream => _messageController.stream;
  List<DeadLetterEntry> get deadLetterQueue => _deadLetterQueue.toList();

  void _initialize() {
    // Start message processing
    _messageStreamSubscription = _messageController.stream
        .where((message) => !message.isExpired)
        .listen(_processMessage, onError: _handleError);

    // Start periodic stats updates
    if (_config.enableMetrics) {
      _statsTimer = Timer.periodic(const Duration(seconds: 10), (_) => _updateStats());
    }

    // Start cleanup timer for expired messages and old requests
    _cleanupTimer = Timer.periodic(const Duration(minutes: 1), (_) => _cleanup());

    _logger.i('MessageBus initialized with config: $_config');
  }

  /// Subscribe to messages on a specific topic
  String subscribe({
    required String topic,
    required IMessageHandler handler,
    IMessageFilter? filter,
    int priority = 0,
  }) {
    if (_isDisposed) {
      throw StateError('MessageBus has been disposed');
    }

    final subscription = Subscription(
      id: _uuid.v4(),
      topic: topic,
      handler: handler,
      filter: filter,
      priority: priority,
      createdAt: DateTime.now(),
    );

    _subscriptions.putIfAbsent(topic, () => <Subscription>[]).add(subscription);
    
    // Sort by priority (higher priority first)
    _subscriptions[topic]!.sort((a, b) => b.priority.compareTo(a.priority));

    _logger.d('Subscribed to topic "$topic" with handler ${handler.runtimeType}');
    _updateStats();
    
    return subscription.id;
  }

  /// Unsubscribe from a topic
  bool unsubscribe(String subscriptionId) {
    if (_isDisposed) return false;

    for (final entry in _subscriptions.entries) {
      final subscriptions = entry.value;
      final index = subscriptions.indexWhere((s) => s.id == subscriptionId);
      
      if (index != -1) {
        final subscription = subscriptions[index];
        subscription.cancel();
        subscriptions.removeAt(index);
        
        if (subscriptions.isEmpty) {
          _subscriptions.remove(entry.key);
        }
        
        _logger.d('Unsubscribed from topic "${entry.key}"');
        _updateStats();
        return true;
      }
    }
    
    return false;
  }

  /// Publish a message to a topic
  Future<void> publish({
    required String topic,
    required Map<String, dynamic> data,
    MessageType type = MessageType.event,
    MessagePriority priority = MessagePriority.normal,
    String? correlationId,
    String? senderId,
    Duration? ttl,
    Map<String, String> headers = const {},
  }) async {
    if (_isDisposed) {
      throw StateError('MessageBus has been disposed');
    }

    final message = Message(
      id: _uuid.v4(),
      type: type,
      topic: topic,
      data: data,
      timestamp: DateTime.now(),
      correlationId: correlationId,
      senderId: senderId,
      priority: priority,
      ttl: ttl ?? _config.messageTimeout,
      headers: headers,
    );

    await _enqueueMessage(message);
    _updateStats();
  }

  /// Send a request and wait for a response
  Future<Message?> request({
    required String topic,
    required Map<String, dynamic> data,
    MessagePriority priority = MessagePriority.normal,
    String? senderId,
    Duration? timeout,
    Map<String, String> headers = const {},
  }) async {
    if (_isDisposed) {
      throw StateError('MessageBus has been disposed');
    }

    final correlationId = _uuid.v4();
    final completer = Completer<Message?>();
    
    _pendingRequests[correlationId] = completer;

    // Set up timeout
    final timeoutDuration = timeout ?? _config.processingTimeout;
    Timer(timeoutDuration, () {
      if (!completer.isCompleted) {
        _pendingRequests.remove(correlationId);
        completer.complete(null);
      }
    });

    try {
      await publish(
        topic: topic,
        data: data,
        type: MessageType.query,
        priority: priority,
        correlationId: correlationId,
        senderId: senderId,
        headers: headers,
      );

      return await completer.future;
    } catch (e) {
      _pendingRequests.remove(correlationId);
      rethrow;
    }
  }

  /// Send a response to a request
  Future<void> respond({
    required String correlationId,
    required Map<String, dynamic> data,
    String? senderId,
    Map<String, String> headers = const {},
  }) async {
    if (_isDisposed) {
      throw StateError('MessageBus has been disposed');
    }

    final message = Message(
      id: _uuid.v4(),
      type: MessageType.response,
      topic: '_response',
      data: data,
      timestamp: DateTime.now(),
      correlationId: correlationId,
      senderId: senderId,
      priority: MessagePriority.high,
      headers: headers,
    );

    // Handle response directly
    final completer = _pendingRequests.remove(correlationId);
    if (completer != null && !completer.isCompleted) {
      completer.complete(message);
    }
  }

  /// Broadcast a message to all subscribers
  Future<void> broadcast({
    required Map<String, dynamic> data,
    MessageType type = MessageType.event,
    MessagePriority priority = MessagePriority.normal,
    String? senderId,
    Map<String, String> headers = const {},
  }) async {
    final topics = _subscriptions.keys.toList();
    
    await Future.wait(topics.map((topic) => 
      publish(
        topic: topic,
        data: data,
        type: type,
        priority: priority,
        senderId: senderId,
        headers: headers,
      )
    ));
  }

  /// Get active subscriptions for a topic
  List<String> getSubscribers(String topic) {
    return _subscriptions[topic]
        ?.where((s) => s.isActive)
        .map((s) => s.handler.runtimeType.toString())
        .toList() ?? [];
  }

  /// Get all active topics
  List<String> getActiveTopics() {
    return _subscriptions.keys.toList();
  }

  Future<void> _enqueueMessage(Message message) async {
    if (_messageQueue.length >= _config.maxQueueSize) {
      _logger.w('Message queue full, dropping oldest message');
      _moveToDeadLetter(_messageQueue.removeFirst(), 'Queue overflow');
    }

    _messageQueue.add(message);
    _messageController.add(message);
    
    final stats = _statsController.value;
    stats.totalMessagesSent++;
    stats.queuedMessages = _messageQueue.length;
  }

  Future<void> _processMessage(Message message) async {
    final startTime = DateTime.now();
    
    try {
      final stats = _statsController.value;
      stats.totalMessagesReceived++;

      // Handle response messages
      if (message.type == MessageType.response && message.correlationId != null) {
        final completer = _pendingRequests.remove(message.correlationId!);
        if (completer != null && !completer.isCompleted) {
          completer.complete(message);
        }
        return;
      }

      // Find subscribers for this topic
      final subscribers = _subscriptions[message.topic]
          ?.where((s) => s.isActive)
          .where((s) => s.filter?.shouldProcess(message) ?? true)
          .toList() ?? [];

      if (subscribers.isEmpty) {
        _logger.d('No subscribers for topic "${message.topic}"');
        return;
      }

      // Process message with each subscriber
      final results = await Future.wait(
        subscribers.map((subscription) => _handleWithTimeout(subscription, message)),
        eagerError: false,
      );

      // Check for failures
      final failures = results.where((error) => error != null).toList();
      if (failures.isNotEmpty) {
        _logger.w('Message processing had ${failures.length} failures: $failures');
        if (failures.length == results.length) {
          // All handlers failed, maybe retry
          await _retryMessage(message, failures.first!);
        }
      }

      stats.totalMessagesProcessed++;
      _updateProcessingTime(startTime);
      
    } catch (e, stackTrace) {
      _logger.e('Error processing message', error: e, stackTrace: stackTrace);
      await _retryMessage(message, e.toString());
    } finally {
      _messageQueue.remove(message);
    }
  }

  Future<String?> _handleWithTimeout(Subscription subscription, Message message) async {
    try {
      final result = await subscription.handler.handleMessage(message)
          .timeout(_config.processingTimeout);
      return result; // null means success, non-null means error
    } catch (e) {
      _logger.w('Handler ${subscription.handler.runtimeType} failed for message ${message.id}: $e');
      return e.toString();
    }
  }

  Future<void> _retryMessage(Message message, String error) async {
    if (message.retryCount >= _config.maxRetries) {
      _moveToDeadLetter(message, error);
      return;
    }

    final retryMessage = message.copyWith(
      id: _uuid.v4(), // New ID for retry
      retryCount: message.retryCount + 1,
      timestamp: DateTime.now(),
    );

    // Exponential backoff
    final delay = Duration(
      milliseconds: _config.retryDelay.inMilliseconds * (1 << message.retryCount)
    );
    
    Timer(delay, () {
      if (!_isDisposed) {
        _enqueueMessage(retryMessage);
      }
    });

    _logger.i('Scheduled retry ${retryMessage.retryCount}/${_config.maxRetries} for message ${message.id}');
  }

  void _moveToDeadLetter(Message message, String error) {
    if (!_config.enableDeadLetterQueue) return;

    if (_deadLetterQueue.length >= _config.deadLetterQueueMaxSize) {
      _deadLetterQueue.removeFirst();
    }

    _deadLetterQueue.add(DeadLetterEntry(
      message: message,
      error: error,
      timestamp: DateTime.now(),
      retryCount: message.retryCount,
    ));

    final stats = _statsController.value;
    stats.totalMessagesFailed++;
    
    _logger.w('Moved message ${message.id} to dead letter queue: $error');
  }

  void _handleError(Object error, StackTrace stackTrace) {
    _logger.e('MessageBus stream error', error: error, stackTrace: stackTrace);
  }

  void _updateStats() {
    if (_isDisposed) return;
    
    final stats = _statsController.value;
    stats.activeSubscriptions = _subscriptions.values
        .expand((subs) => subs)
        .where((sub) => sub.isActive)
        .length;
    stats.queuedMessages = _messageQueue.length;
    
    _statsController.add(stats);
  }

  void _updateProcessingTime(DateTime startTime) {
    final processingTime = DateTime.now().difference(startTime).inMilliseconds.toDouble();
    final stats = _statsController.value;
    
    if (stats.totalMessagesProcessed == 0) {
      stats.averageProcessingTime = processingTime;
    } else {
      stats.averageProcessingTime = 
          (stats.averageProcessingTime * (stats.totalMessagesProcessed - 1) + processingTime) / 
          stats.totalMessagesProcessed;
    }
  }

  void _cleanup() {
    if (_isDisposed) return;

    // Clean up expired pending requests
    final now = DateTime.now();
    final expiredRequests = _pendingRequests.entries
        .where((entry) => now.difference(entry.value.isCompleted ? now : now)
            .compareTo(_config.processingTimeout) > 0)
        .map((entry) => entry.key)
        .toList();

    for (final correlationId in expiredRequests) {
      final completer = _pendingRequests.remove(correlationId);
      if (completer != null && !completer.isCompleted) {
        completer.complete(null);
      }
    }

    // Clean up inactive subscriptions
    for (final entry in _subscriptions.entries.toList()) {
      entry.value.removeWhere((sub) => !sub.isActive);
      if (entry.value.isEmpty) {
        _subscriptions.remove(entry.key);
      }
    }

    _logger.d('Cleanup completed: removed ${expiredRequests.length} expired requests');
  }

  /// Dispose of the message bus
  Future<void> dispose() async {
    if (_isDisposed) return;
    
    _isDisposed = true;
    _logger.i('Disposing MessageBus...');

    // Cancel timers
    _statsTimer?.cancel();
    _cleanupTimer?.cancel();

    // Cancel subscription
    await _messageStreamSubscription.cancel();

    // Complete pending requests
    for (final completer in _pendingRequests.values) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }
    _pendingRequests.clear();

    // Cancel all subscriptions
    for (final subscriptions in _subscriptions.values) {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    }
    _subscriptions.clear();

    // Close streams
    await _messageController.close();
    await _statsController.close();

    // Clear queues
    _messageQueue.clear();
    _deadLetterQueue.clear();

    _logger.i('MessageBus disposed');
  }
}