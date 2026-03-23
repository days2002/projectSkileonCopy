class DirectMessage {
  final int messageId;
  final int connectionId;
  final int senderId;
  final String senderName;
  final String content;
  final DateTime timestamp;
  final bool isRead;

  DirectMessage({
    required this.messageId,
    required this.connectionId,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.timestamp,
    required this.isRead,
  });

  factory DirectMessage.fromMap(Map<String, dynamic> map) {
    return DirectMessage(
      messageId: map['messageId'] ?? map['MessageID'] ?? 0,
      connectionId: map['connectionId'] ?? map['ConnectionID'] ?? 0,
      senderId: map['senderId'] ?? map['SenderID'] ?? 0,
      senderName: map['senderName'] ?? map['SenderName'] ?? 'Unknown',
      content: map['content'] ?? map['Content'] ?? '',
      timestamp: _parseTimestamp(map['timestamp'] ?? map['Timestamp']),
      isRead: map['isRead'] ?? map['IsRead'] ?? false,
    );
  }

  static DateTime _parseTimestamp(dynamic timestamp) {
    if (timestamp is DateTime) return timestamp;
    if (timestamp is String) {
      try {
        return DateTime.parse(timestamp).toLocal();
      } catch (e) {
        return DateTime.now();
      }
    }
    return DateTime.now();
  }

  Map<String, dynamic> toMap() {
    return {
      'messageId': messageId,
      'connectionId': connectionId,
      'senderId': senderId,
      'senderName': senderName,
      'content': content,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
    };
  }
}

class Conversation {
  final int connectionId;
  final int otherUserId;
  final String otherUserName;
  final String? otherUserProfilePictureURL;
  final DirectMessage? lastMessage;
  final int unreadCount;
  final DateTime since;

  Conversation({
    required this.connectionId,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserProfilePictureURL,
    this.lastMessage,
    required this.unreadCount,
    required this.since,
  });

  factory Conversation.fromMap(Map<String, dynamic> map) {
    final otherUser = map['otherUser'] as Map<String, dynamic>? ?? {};
    final lastMsg = map['lastMessage'] as Map<String, dynamic>?;

    return Conversation(
      connectionId: map['connectionId'] ?? map['ConnectionID'] ?? 0,
      otherUserId: otherUser['id'] ?? 0,
      otherUserName: otherUser['name'] ?? 'Unknown',
      otherUserProfilePictureURL: otherUser['profilePictureURL'],
      lastMessage: lastMsg != null ? DirectMessage.fromMap(lastMsg) : null,
      unreadCount: map['unreadCount'] ?? 0,
      since: _parseTimestamp(map['since']),
    );
  }

  static DateTime _parseTimestamp(dynamic timestamp) {
    if (timestamp is DateTime) return timestamp;
    if (timestamp is String) {
      try {
        return DateTime.parse(timestamp).toLocal();
      } catch (e) {
        return DateTime.now();
      }
    }
    return DateTime.now();
  }

  Map<String, dynamic> toMap() {
    return {
      'connectionId': connectionId,
      'otherUser': {
        'id': otherUserId,
        'name': otherUserName,
        'profilePictureURL': otherUserProfilePictureURL,
      },
      'lastMessage': lastMessage?.toMap(),
      'unreadCount': unreadCount,
      'since': since.toIso8601String(),
    };
  }
}
