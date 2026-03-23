class ServiceRequest {
  final int connectionId;
  final int userAId;
  final int userBId;
  final String status;
  final DateTime since;
  final String title;
  final String? description;
  final String? skillsNeeded;
  final String? attachmentURL;

  ServiceRequest({
    required this.connectionId,
    required this.userAId,
    required this.userBId,
    required this.status,
    required this.since,
    required this.title,
    this.description,
    this.skillsNeeded,
    this.attachmentURL,
  });

  factory ServiceRequest.fromJson(Map<String, dynamic> json) {
    return ServiceRequest(
      connectionId: json['connectionId'] ?? json['ConnectionId'] ?? 0,
      userAId: json['userA_Id'] ?? json['UserA_Id'] ?? 0,
      userBId: json['userB_Id'] ?? json['UserB_Id'] ?? 0,
      status: json['status'] ?? json['Status'] ?? 'Open',
      since:
          json['since'] != null
              ? DateTime.parse(json['since'])
              : (json['Since'] != null
                  ? DateTime.parse(json['Since'])
                  : DateTime.now()),
      title: json['title'] ?? json['Title'] ?? '',
      description: json['description'] ?? json['Description'],
      skillsNeeded: json['skillsNeeded'] ?? json['SkillsNeeded'],
      attachmentURL: json['attachmentURL'] ?? json['AttachmentURL'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'connectionId': connectionId,
      'userA_Id': userAId,
      'userB_Id': userBId,
      'status': status,
      'since': since.toIso8601String(),
      'title': title,
      'description': description,
      'skillsNeeded': skillsNeeded,
      'attachmentURL': attachmentURL,
    };
  }

  // Helper to check if this is an open request (UserB_Id is 0)
  bool get isOpen => userBId == 0;

  // Helper to format time ago
  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(since);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
}

// Skill categories mapping
class SkillCategory {
  final int id;
  final String name;
  final String icon;

  const SkillCategory({
    required this.id,
    required this.name,
    required this.icon,
  });

  static const List<SkillCategory> allSkills = [
    SkillCategory(id: 1, name: 'Mathematics', icon: '🔢'),
    SkillCategory(id: 2, name: 'Computer Science', icon: '💻'),
    SkillCategory(id: 3, name: 'Physics', icon: '⚛️'),
    SkillCategory(id: 4, name: 'Chemistry', icon: '🧪'),
    SkillCategory(id: 5, name: 'Biology', icon: '🧬'),
    SkillCategory(id: 6, name: 'English/Language Arts', icon: '📚'),
    SkillCategory(id: 7, name: 'History', icon: '🏛️'),
    SkillCategory(id: 8, name: 'Economics', icon: '💰'),
    SkillCategory(id: 9, name: 'Psychology', icon: '🧠'),
    SkillCategory(id: 10, name: 'Engineering', icon: '⚙️'),
  ];

  static SkillCategory? getById(int id) {
    try {
      return allSkills.firstWhere((skill) => skill.id == id);
    } catch (e) {
      return null;
    }
  }
}
