class Message {
  final int messageId;
  final int groupId;
  final int senderId;
  final String messageText;
  final DateTime? createdAt;
  final String? senderName;

  Message({
    required this.messageId,
    required this.groupId,
    required this.senderId,
    required this.messageText,
    this.createdAt,
    this.senderName,
  });

  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      messageId: map['MessageID'] ?? map['messageId'] ?? map['message_id'] ?? 0,
      groupId:
          map['GroupID'] ??
          map['GroupId'] ??
          map['groupId'] ??
          map['groupID'] ??
          map['group_id'] ??
          0,
      senderId:
          map['SenderID'] ??
          map['SenderId'] ??
          map['senderId'] ??
          map['senderID'] ??
          map['sender_id'] ??
          0,
      messageText:
          map['MessageText'] ??
          map['messageText'] ??
          map['message_text'] ??
          map['content'] ??
          map['Content'] ??
          map['message'] ??
          map['Message'] ??
          map['text'] ??
          map['Text'] ??
          map['body'] ??
          map['Body'] ??
          '',
      senderName:
          map['SenderName'] ??
          map['senderName'] ??
          map['sender_name'] ??
          map['SenderName'] ??
          map['senderName'],
      createdAt:
          map['CreatedAt'] != null
              ? DateTime.tryParse(map['CreatedAt'])
              : (map['timestamp'] != null
                  ? DateTime.tryParse(map['timestamp'])
                  : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'MessageID': messageId,
      'GroupID': groupId,
      'SenderID': senderId,
      'MessageText': messageText,
      'SenderName': senderName,
      'CreatedAt': createdAt?.toIso8601String(),
    };
  }
}
