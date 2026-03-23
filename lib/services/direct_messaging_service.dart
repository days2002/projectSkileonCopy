import 'package:signalr_netcore/signalr_client.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../API_Auth.dart';
import '../session.dart';
import '../models/direct_message.dart';

class DirectMessagingService {
  static final DirectMessagingService _instance =
      DirectMessagingService._internal();

  factory DirectMessagingService() {
    return _instance;
  }

  DirectMessagingService._internal();

  HubConnection? _hubConnection;
  final APIAuth _apiAuth = APIAuth();
  bool _isConnected = false;

  // Stream controllers for direct message events
  final StreamController<DirectMessage> _messageReceived =
      StreamController<DirectMessage>.broadcast();
  final StreamController<Map<String, dynamic>> _messagesMarkedAsRead =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<String> _errorOccurred =
      StreamController<String>.broadcast();

  // Getters for streams
  Stream<DirectMessage> get onMessageReceived => _messageReceived.stream;
  Stream<Map<String, dynamic>> get onMessagesMarkedAsRead =>
      _messagesMarkedAsRead.stream;
  Stream<String> get onError => _errorOccurred.stream;

  bool get isConnected => _isConnected;

  /// Initialize and connect to the SignalR hub for direct messaging
  Future<void> connectToDirectMessaging() async {
    if (_hubConnection != null && _isConnected) {
      print('[DM SignalR] Already connected');
      return;
    }

    try {
      final token = Session.jwtToken ?? '';
      if (token.isEmpty) {
        throw Exception('No JWT token available - user must login first');
      }

      final baseUrl = _apiAuth.baseUrl;
      final cleanBaseUrl = baseUrl
          .replaceAll('/api', '')
          .replaceAll(RegExp(r'/+$'), '');

      // Connect to the chat hub
      final hubUrl = '$cleanBaseUrl/chatHub?access_token=$token';

      print('[DM SignalR] Connecting to: $hubUrl');

      _hubConnection =
          HubConnectionBuilder()
              .withUrl(hubUrl)
              .withAutomaticReconnect(retryDelays: [1000, 3000, 5000])
              .build();

      // Register event handlers for direct messaging
      _hubConnection!.on('ReceiveDirectMessage', _handleReceiveDirectMessage);
      _hubConnection!.on('MessagesMarkedAsRead', _handleMessagesMarkedAsRead);
      _hubConnection!.on('Error', _handleError);

      print('[DM SignalR] Registered event handlers');

      // Start connection
      await _hubConnection!.start();
      _isConnected = true;

      print('[DM SignalR] Successfully connected to direct messaging hub');
      print('[DM SignalR] Connection state: ${_hubConnection?.state}');
    } catch (e) {
      print('[DM SignalR] Connection error: $e');
      _hubConnection = null;
      _isConnected = false;
      _errorOccurred.add('Failed to connect to direct messaging: $e');
      rethrow;
    }
  }

  /// Disconnect from the hub
  Future<void> disconnectFromDirectMessaging() async {
    if (_hubConnection != null) {
      await _hubConnection!.stop();
      _hubConnection = null;
      _isConnected = false;
      print('[DM SignalR] Disconnected from direct messaging hub');
    }
  }

  /// Join a direct message conversation
  Future<void> joinConnection(int connectionId) async {
    if (_hubConnection == null || !_isConnected) {
      await connectToDirectMessaging();
    }

    try {
      print('[DM SignalR] Joining connection $connectionId');
      await _hubConnection!.invoke('JoinConnection', args: [connectionId]);
      print('[DM SignalR] Successfully joined connection $connectionId');
    } catch (e) {
      print('[DM SignalR] Error joining connection: $e');
      _errorOccurred.add('Failed to join conversation: $e');
      rethrow;
    }
  }

  /// Send a direct message
  Future<void> sendDirectMessage(int connectionId, String messageText) async {
    if (_hubConnection == null || !_isConnected) {
      await connectToDirectMessaging();
    }

    try {
      final senderId = Session.userID ?? 0;
      if (senderId == 0) {
        throw Exception('User ID not available');
      }

      print('[DM SignalR] Sending message to connection $connectionId');
      print('[DM SignalR] - senderId: $senderId');
      print('[DM SignalR] - content: "$messageText"');

      await _hubConnection!.invoke(
        'SendDirectMessage',
        args: [connectionId, senderId, messageText],
      );

      print('[DM SignalR] Message sent successfully');
    } catch (e) {
      print('[DM SignalR] Error sending message: $e');
      _errorOccurred.add('Failed to send message: $e');
      rethrow;
    }
  }

  /// Mark messages as read
  Future<void> markDirectMessagesAsRead(int connectionId) async {
    if (_hubConnection == null || !_isConnected) {
      await connectToDirectMessaging();
    }

    try {
      final userId = Session.userID ?? 0;
      if (userId == 0) {
        throw Exception('User ID not available');
      }

      print(
        '[DM SignalR] Marking messages as read for connection $connectionId',
      );

      await _hubConnection!.invoke(
        'MarkDirectMessagesAsRead',
        args: [connectionId, userId],
      );

      print('[DM SignalR] Messages marked as read');
    } catch (e) {
      print('[DM SignalR] Error marking messages as read: $e');
      // Don't throw - this is not critical
    }
  }

  // ==================== REST API Methods ====================

  /// Get all conversations for the current user
  Future<List<Conversation>> getConversations() async {
    try {
      final userId = Session.userID ?? 0;
      if (userId == 0) {
        throw Exception('User ID not available');
      }

      final token = Session.jwtToken ?? '';
      final url = Uri.parse(
        '${_apiAuth.baseUrl}/directmessages/user/$userId/conversations',
      );

      print('[DM REST] Fetching conversations for user $userId');
      print('[DM REST] URL: $url');

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      print('[DM REST] Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body) ?? [];
        final conversations =
            data
                .map(
                  (item) => Conversation.fromMap(item as Map<String, dynamic>),
                )
                .toList();

        print('[DM REST] Fetched ${conversations.length} conversations');
        return conversations;
      } else if (response.statusCode == 404) {
        // Endpoint not found - return empty list (backend not ready)
        print(
          '[DM REST] Conversations endpoint not found (404) - Backend may not have this endpoint yet',
        );
        return [];
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized - please login again');
      } else {
        throw Exception(
          'Failed to fetch conversations: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('[DM REST] Error fetching conversations: $e');
      // Return empty list instead of throwing - allows app to continue
      return [];
    }
  }

  /// Get message history for a connection
  Future<List<DirectMessage>> getConversationHistory(int connectionId) async {
    try {
      final token = Session.jwtToken ?? '';
      final url = Uri.parse(
        '${_apiAuth.baseUrl}/directmessages/connection/$connectionId',
      );

      print('[DM REST] Fetching message history for connection $connectionId');
      print('[DM REST] URL: $url');

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      print('[DM REST] Response status: ${response.statusCode}');
      print('[DM REST] Response body: ${response.body}');

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body) ?? [];
        final messages =
            data
                .map(
                  (item) => DirectMessage.fromMap(item as Map<String, dynamic>),
                )
                .toList();

        print('[DM REST] Fetched ${messages.length} messages');
        return messages;
      } else if (response.statusCode == 404) {
        // Endpoint not found - return empty list (backend not ready)
        print(
          '[DM REST] Endpoint not found (404) - Backend may not have this endpoint yet',
        );
        return [];
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized - please login again');
      } else {
        throw Exception('Failed to fetch messages: ${response.statusCode}');
      }
    } catch (e) {
      print('[DM REST] Error fetching message history: $e');
      // Return empty list instead of throwing - allows chat to work without history
      return [];
    }
  }

  /// Get unread message count for a connection
  Future<int> getUnreadCount(int connectionId) async {
    try {
      final userId = Session.userID ?? 0;
      if (userId == 0) {
        throw Exception('User ID not available');
      }

      final token = Session.jwtToken ?? '';
      final url = Uri.parse(
        '${_apiAuth.baseUrl}/directmessages/connection/$connectionId/unread/$userId',
      );

      print('[DM REST] Fetching unread count for connection $connectionId');

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final unreadCount = json.decode(response.body) ?? 0;
        print('[DM REST] Unread count: $unreadCount');
        return unreadCount;
      } else if (response.statusCode == 404) {
        // Endpoint not found - return 0
        print('[DM REST] Unread count endpoint not found (404)');
        return 0;
      } else {
        print('[DM REST] Failed to fetch unread count: ${response.statusCode}');
        return 0;
      }
    } catch (e) {
      print('[DM REST] Error fetching unread count: $e');
      return 0;
    }
  }

  /// Mark messages as read via REST (fallback if SignalR unavailable)
  Future<int> markAsReadRest(int connectionId) async {
    try {
      final userId = Session.userID ?? 0;
      if (userId == 0) {
        throw Exception('User ID not available');
      }

      final token = Session.jwtToken ?? '';
      final url = Uri.parse(
        '${_apiAuth.baseUrl}/directmessages/markread/$connectionId/$userId',
      );

      print('[DM REST] Marking messages as read via REST');

      final response = await http.put(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final result = json.decode(response.body) ?? {};
        final markedCount = result['markedCount'] ?? 0;
        print('[DM REST] Marked $markedCount messages as read');
        return markedCount;
      } else {
        throw Exception(
          'Failed to mark messages as read: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('[DM REST] Error marking messages as read: $e');
      rethrow;
    }
  }

  /// Send message via REST (fallback if SignalR unavailable)
  Future<void> sendMessageRest(int connectionId, String messageText) async {
    try {
      final senderId = Session.userID ?? 0;
      if (senderId == 0) {
        throw Exception('User ID not available');
      }

      final token = Session.jwtToken ?? '';
      final url = Uri.parse('${_apiAuth.baseUrl}/directmessages');

      print('[DM REST] Sending message via REST');

      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'connectionId': connectionId,
          'senderId': senderId,
          'content': messageText,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        print('[DM REST] Message sent via REST');
      } else {
        throw Exception('Failed to send message: ${response.statusCode}');
      }
    } catch (e) {
      print('[DM REST] Error sending message: $e');
      _errorOccurred.add('Failed to send message: $e');
      rethrow;
    }
  }

  // ==================== SignalR Event Handlers ====================

  void _handleReceiveDirectMessage(List<Object?>? args) {
    try {
      if (args == null || args.isEmpty) {
        print('[DM SignalR] Received empty message data');
        return;
      }

      final messageData = args[0];
      print('[DM SignalR] Raw message data: $messageData');

      if (messageData is Map<String, dynamic>) {
        final message = DirectMessage.fromMap(messageData);
        print(
          '[DM SignalR] Message received from ${message.senderName}: ${message.content}',
        );
        _messageReceived.add(message);
      } else {
        print(
          '[DM SignalR] Unexpected message data type: ${messageData.runtimeType}',
        );
      }
    } catch (e) {
      print('[DM SignalR] Error handling received message: $e');
      _errorOccurred.add('Error processing message: $e');
    }
  }

  void _handleMessagesMarkedAsRead(List<Object?>? args) {
    try {
      if (args == null || args.isEmpty) {
        print('[DM SignalR] Received empty read status data');
        return;
      }

      final readData = args[0];
      print('[DM SignalR] Read status data: $readData');

      if (readData is Map<String, dynamic>) {
        final count = readData['count'] ?? 0;
        print(
          '[DM SignalR] ${count} messages marked as read for connection ${readData['connectionId']}',
        );
        _messagesMarkedAsRead.add(readData);
      }
    } catch (e) {
      print('[DM SignalR] Error handling read status: $e');
    }
  }

  void _handleError(List<Object?>? args) {
    try {
      final errorMessage =
          args != null && args.isNotEmpty
              ? args[0].toString()
              : 'Unknown error';
      print('[DM SignalR] Error from hub: $errorMessage');
      _errorOccurred.add(errorMessage);
    } catch (e) {
      print('[DM SignalR] Error handling error: $e');
    }
  }

  /// Dispose resources
  void dispose() {
    _messageReceived.close();
    _messagesMarkedAsRead.close();
    _errorOccurred.close();
  }
}
