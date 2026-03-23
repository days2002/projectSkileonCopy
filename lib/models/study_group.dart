class StudyGroup {
  final int groupId;
  final String name;
  final String description;
  final String members; // comma-separated user IDs or names
  final String topics; // comma-separated topics
  final DateTime? meetingTime;
  final String inviteCode;
  final String creatorName; // The user who created the group

  const StudyGroup({
    required this.groupId,
    required this.name,
    required this.description,
    required this.members,
    required this.topics,
    required this.meetingTime,
    required this.inviteCode,
    required this.creatorName,
  });

  factory StudyGroup.fromMap(Map<String, dynamic> map) {
    return StudyGroup(
      groupId: _toInt(
        map['groupId'] ?? map['GroupId'] ?? map['id'] ?? map['Id'],
      ),
      name:
          (map['groupNames'] ??
                  map['GroupNames'] ??
                  map['name'] ??
                  map['Name'] ??
                  'Untitled Group')
              .toString(),
      description: (map['description'] ?? map['Description'] ?? '').toString(),
      members: (map['members'] ?? map['Members'] ?? '').toString(),
      topics: (map['topics'] ?? map['Topics'] ?? '').toString(),
      meetingTime:
          map['meetingTime'] == null
              ? null
              : DateTime.tryParse(map['meetingTime'].toString()),
      inviteCode: (map['inviteCode'] ?? map['InviteCode'] ?? '').toString(),
      creatorName:
          (map['creatorName'] ?? map['CreatorName'] ?? 'Unknown').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'groupId': groupId,
      'name': name,
      'description': description,
      'members': members,
      'topics': topics,
      'meetingTime': meetingTime?.toIso8601String(),
      'inviteCode': inviteCode,
      'creatorName': creatorName,
    };
  }

  StudyGroup copyWith({
    int? groupId,
    String? name,
    String? description,
    String? members,
    String? topics,
    DateTime? meetingTime,
    String? inviteCode,
    String? creatorName,
  }) {
    return StudyGroup(
      groupId: groupId ?? this.groupId,
      name: name ?? this.name,
      description: description ?? this.description,
      members: members ?? this.members,
      topics: topics ?? this.topics,
      meetingTime: meetingTime ?? this.meetingTime,
      inviteCode: inviteCode ?? this.inviteCode,
      creatorName: creatorName ?? this.creatorName,
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    return int.tryParse(value.toString()) ?? 0;
  }
}
