import 'package:signalr_netcore/signalr_client.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../API_Auth.dart';
import '../session.dart';
import '../models/message.dart';
import '../study_group_service.dart';

class SignalRService {
  static final SignalRService _instance = SignalRService._internal();

  factory SignalRService() {
    return _instance;
  }

  SignalRService._internal();

  HubConnection? _hubConnection;
  final APIAuth _apiAuth = APIAuth();
  bool _useRestFallback = false;
  Timer? _pollTimer;

  // Azure SignalR Service configuration
  static const String SIGNALR_SERVICE_URL =
      'https://skileon42.service.signalr.net';
  static const String SIGNALR_ACCESS_KEY =
      'DXxp0T2StUUxCefwqYMjNwl9csbsktMPxxDCLhh34O33rhHG5lqQJQQJ99CAAC1i4TkXJ3w3AAAAASRSiQgw';

  // Stream controllers for message events
  final Map<int, List<Function(Message)>> _messageListeners = {};
  final Map<int, DateTime> _lastPollTime = {};

  /// Connect to the SignalR hub with JWT authentication
  Future<void> connect() async {
    if (_hubConnection != null &&
        _hubConnection!.state == HubConnectionState.Connected) {
      return; // Already connected
    }

    try {
      // Get JWT token from session
      final token = Session.jwtToken ?? '';
      if (token.isEmpty) {
        throw Exception('No JWT token available - user must login first');
      }

      // Construct hub URL - keep HTTPS scheme (signalr_netcore will handle protocol upgrade)
      final baseUrl = _apiAuth.baseUrl;
      final cleanBaseUrl = baseUrl
          .replaceAll('/api', '')
          .replaceAll(RegExp(r'/+$'), '');

      // Use JWT token for authentication - same hub as DM (chatHub handles both)
      final hubUrl = '$cleanBaseUrl/chatHub?access_token=$token';

      print('[SignalR] Connecting to: $hubUrl (with JWT token)');

      _hubConnection =
          HubConnectionBuilder()
              .withUrl(hubUrl)
              .withAutomaticReconnect(retryDelays: [1000, 3000, 5000])
              .build();

      // Register event handlers
      _hubConnection!.on('ReceiveMessage', _handleReceiveMessage);
      _hubConnection!.on('UserJoinedGroup', _handleUserJoined);
      _hubConnection!.on('UserLeftGroup', _handleUserLeft);

      print(
        '[SignalR] Registered event handlers: ReceiveMessage, UserJoinedGroup, UserLeftGroup',
      );

      // Start connection
      if (_hubConnection != null) {
        await _hubConnection!.start();
      }

      print('[SignalR] Successfully connected to SignalR hub with JWT');
      print('[SignalR] Connection state: ${_hubConnection?.state}');
    } catch (e) {
      print('[SignalR] Connection error: $e');
      _hubConnection = null;
      rethrow;
    }
  }

  /// Disconnect from the hub
  Future<void> disconnect() async {
    _stopRestPolling();
    if (_hubConnection != null) {
      await _hubConnection!.stop();
      _hubConnection = null;
      print('[SignalR] Disconnected from hub');
    }
  }

  /// Join a group
  Future<void> joinGroup(int groupId) async {
    if (_hubConnection == null ||
        _hubConnection!.state != HubConnectionState.Connected) {
      await connect();
    }

    try {
      await _hubConnection!.invoke('JoinGroup', args: [groupId]);
      print('[SignalR] Joined group $groupId');
    } catch (e) {
      print('[SignalR] Error joining group: $e');
      rethrow;
    }
  }

  /// Leave a group
  Future<void> leaveGroup(int groupId) async {
    if (_hubConnection == null ||
        _hubConnection!.state != HubConnectionState.Connected) {
      return;
    }

    try {
      await _hubConnection!.invoke('LeaveGroup', args: [groupId]);
      print('[SignalR] Left group $groupId');
    } catch (e) {
      print('[SignalR] Error leaving group: $e');
    }
  }

  /// Send a message to a group (SignalR only - messages should NOT go through REST)
  Future<void> sendMessage(int groupId, String messageText) async {
    if (_hubConnection == null ||
        _hubConnection!.state != HubConnectionState.Connected) {
      await connect();
    }

    try {
      final userId = Session.userID ?? 0;
      final userName = Session.userName ?? 'Anonymous';

      print('[SignalR] 📤 Calling SendMessage hub method');
      print('[SignalR] - groupId: $groupId');
      print('[SignalR] - userId: $userId');
      print('[SignalR] - userName: $userName');
      print('[SignalR] - messageText: "$messageText"');
      print('[SignalR] - Connection state: ${_hubConnection!.state}');

      // Messages MUST be sent through SignalR for real-time delivery
      // There is NO REST POST endpoint - use SignalR only
      final result = await _hubConnection!.invoke(
        'SendMessage',
        args: [groupId, messageText, userId, userName],
      );
      print('[SignalR] ✅ Hub method completed');
      print('[SignalR] Return value: $result');
      print('[SignalR] Return value type: ${result.runtimeType}');
    } catch (e) {
      print('[SignalR] ❌ SendMessage hub method failed: $e');
      print('[SignalR] Backend SendMessage implementation may need debugging');
      rethrow;
    }
  }

  /// Register a listener for incoming messages in a group
  void onMessageReceived(int groupId, Function(Message) callback) {
    if (!_messageListeners.containsKey(groupId)) {
      _messageListeners[groupId] = [];
    }
    _messageListeners[groupId]!.add(callback);
  }

  /// Remove a listener
  void offMessageReceived(int groupId, Function(Message) callback) {
    if (_messageListeners.containsKey(groupId)) {
      _messageListeners[groupId]!.remove(callback);
    }
  }

  /// Start REST polling fallback (public method)
  void startRestPolling(int groupId) {
    _startRestPolling(groupId);
  }

  /// Handle incoming messages from the hub
  void _handleReceiveMessage(List<dynamic>? args) {
    if (args == null || args.isEmpty) {
      print('[SignalR] ReceiveMessage called with empty args');
      return;
    }

    try {
      print(
        '[SignalR] ReceiveMessage event received with ${args.length} arguments',
      );
      print('[SignalR] Raw message data: $args');

      final messageData = args[0];
      final message = Message.fromMap(
        messageData is Map<String, dynamic> ? messageData : {},
      );

      print(
        '[SignalR] Parsed message: messageId=${message.messageId}, groupId=${message.groupId}, text="${message.messageText}"',
      );

      // Notify all listeners for this group
      if (_messageListeners.containsKey(message.groupId)) {
        for (final listener in _messageListeners[message.groupId]!) {
          listener(message);
        }
        print(
          '[SignalR] Message delivered to ${_messageListeners[message.groupId]!.length} listeners',
        );
      } else {
        print(
          '[SignalR] ⚠️  No listeners registered for group ${message.groupId}',
        );
      }
    } catch (e) {
      print('[SignalR] Error handling ReceiveMessage: $e');
    }
  }

  /// Handle user joined event
  void _handleUserJoined(List<dynamic>? args) {
    if (args == null || args.isEmpty) return;
    final userName = args[0];
    print('[SignalR] User joined: $userName');
  }

  /// Handle user left event
  void _handleUserLeft(List<dynamic>? args) {
    if (args == null || args.isEmpty) return;
    final userName = args[0];
    print('[SignalR] User left: $userName');
  }

  /// Check connection status
  bool get isConnected =>
      _hubConnection != null &&
      _hubConnection!.state == HubConnectionState.Connected;

  /// Start REST polling fallback for a group (used when SignalR fails)
  void _startRestPolling(int groupId) {
    if (_useRestFallback && _pollTimer != null) return;

    _useRestFallback = true;
    _lastPollTime[groupId] = DateTime.now();

    _pollTimer = Timer.periodic(Duration(seconds: 3), (_) async {
      try {
        final service = StudyGroupService();
        // Use the old REST endpoint that was working
        final messages = await service.fetchMessages(groupId: groupId);

        for (final msg in messages) {
          if (msg.groupId == groupId) {
            // Only notify if this is a new message (after last poll)
            final lastTime = _lastPollTime[groupId] ?? DateTime.now();
            if (msg.createdAt != null && msg.createdAt!.isAfter(lastTime)) {
              if (_messageListeners.containsKey(groupId)) {
                for (final listener in _messageListeners[groupId]!) {
                  listener(msg);
                }
              }
            }
          }
        }

        _lastPollTime[groupId] = DateTime.now();
      } catch (e) {
        print('[SignalR Fallback] Polling error: $e');
      }
    });

    print('[SignalR] Using REST polling fallback');
  }

  /// Stop REST polling
  void _stopRestPolling() {
    if (_pollTimer != null) {
      _pollTimer!.cancel();
      _pollTimer = null;
    }
    _useRestFallback = false;
  }
}
