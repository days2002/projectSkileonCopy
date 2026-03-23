import 'models/message.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'API_Auth.dart';
import 'session.dart';
import 'models/study_group.dart';

class StudyGroupService {
  // Fetch message history for a group (REST endpoint for initial load)
  Future<List<Message>> fetchMessageHistory({required int groupId}) async {
    final response = await _client.get(
      Uri.parse('${_apiAuth.baseUrl}/groupmessages/group/$groupId'),
      headers: _headers,
    );
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is List) {
        return decoded.map<Message>((m) => Message.fromMap(m)).toList();
      }
      final items = _asMapList(decoded);
      return items.map(Message.fromMap).toList();
    }
    throw Exception(
      'Unable to fetch message history (${response.statusCode}): ${response.body}',
    );
  }

  // Fetch messages for a group
  Future<List<Message>> fetchMessages({required int groupId}) async {
    final endpoint = '${_apiAuth.baseUrl}/groupmessages/group/$groupId';
    print('[StudyGroupService] Fetching from: $endpoint');
    print(
      '[StudyGroupService] JWT token present: ${Session.jwtToken != null && Session.jwtToken!.isNotEmpty}',
    );
    print(
      '[StudyGroupService] JWT token length: ${Session.jwtToken?.length ?? 0}',
    );

    final response = await _client.get(
      Uri.parse(endpoint),
      headers: _headers, // Now includes Bearer token
    );

    print('[StudyGroupService] Response status: ${response.statusCode}');
    print('[StudyGroupService] Response body: ${response.body}');

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      print(
        '[StudyGroupService] Raw API response for group $groupId: ${decoded.toString().substring(0, math.min(500, decoded.toString().length))}...',
      );
      if (decoded is List) {
        final messages =
            decoded.map<Message>((m) {
              return Message.fromMap(m);
            }).toList();
        print(
          '[StudyGroupService] Parsed ${messages.length} messages for group $groupId',
        );

        // Check actual groupIds in response
        Set<int> groupIds = {};
        for (var msg in messages) {
          groupIds.add(msg.groupId);
        }
        print('[StudyGroupService] GroupIds in response: $groupIds');

        return messages;
      }
      final items = _asMapList(decoded);
      final messages = items.map(Message.fromMap).toList();
      print(
        '[StudyGroupService] Parsed ${messages.length} messages from decoded list for group $groupId',
      );
      return messages;
    }
    throw Exception(
      'Unable to fetch messages (${response.statusCode}): ${response.body}',
    );
  }

  // ⚠️  NOTE: Messages should be sent through SignalR, not REST
  // This method is deprecated - use SignalRService.sendMessage() instead
  // REST POST is not implemented on the backend for group messages
  // Keeping this for reference, but it will return 405 Method Not Allowed
  @Deprecated('Use SignalRService.sendMessage() instead')
  Future<Message> sendMessage({
    required int groupId,
    required int senderId,
    required String messageText,
  }) async {
    final userId = Session.userID ?? 0;
    final endpoint =
        '${_apiAuth.baseUrl}/groupmessages/group/$groupId?userId=$userId';
    print(
      '[StudyGroupService] ⚠️  sendMessage via REST is deprecated - use SignalR instead',
    );
    print('[StudyGroupService] (Attempting $endpoint anyway...)');

    final payload = {
      'groupId': groupId,
      'senderId': senderId,
      'messageText': messageText,
      'content': messageText,
      'timestamp': DateTime.now().toIso8601String(),
    };

    final response = await _client.post(
      Uri.parse(endpoint),
      headers: _headers,
      body: json.encode(payload),
    );
    print('[StudyGroupService] Response status: ${response.statusCode}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        return Message.fromMap(decoded['data'] ?? decoded);
      }
      if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
        return Message.fromMap(decoded.first as Map<String, dynamic>);
      }
      throw Exception('Invalid message response: ${response.body}');
    }
    throw Exception(
      'Unable to send message via REST (${response.statusCode}): ${response.body}. Use SignalR instead.',
    );
  }

  StudyGroupService({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  final http.Client _client;
  final APIAuth _apiAuth = APIAuth();

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};

    // Add JWT Bearer token if available
    if (Session.jwtToken != null && Session.jwtToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer ${Session.jwtToken}';
    }

    return headers;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('${_apiAuth.baseUrl}$path');
    if (query == null) return uri;
    return uri.replace(queryParameters: query);
  }

  Future<List<StudyGroup>> fetchUserGroups(int userId) async {
    final uri = _uri('/study-groups', {'userId': userId.toString()});
    final response = await _client.get(uri, headers: _headers);

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      final items = _asMapList(decoded);
      return items.map(StudyGroup.fromMap).toList();
    }

    throw Exception(
      'Unable to load study groups (${response.statusCode}): ${response.body}',
    );
  }

  Future<List<StudyGroup>> getGroups() async {
    final response = await _client.get(
      Uri.parse('${_apiAuth.baseUrl}/studygroups'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      final items = _asMapList(decoded);
      return items.map(StudyGroup.fromMap).toList();
    }

    throw Exception(
      'Unable to load groups (${response.statusCode}): ${response.body}',
    );
  }

  Future<StudyGroup> createGroup({
    required String groupNames,
    required String topics,
    required String description,
    required List<String> members,
    required DateTime meetingTime,
    required String creatorName,
    required String inviteCode,
  }) async {
    // Use PascalCase keys to match StudyGroupDto (if the API naming policy is default/null)
    final payload = <String, dynamic>{
      'GroupNames': groupNames.trim(),
      'Topics': topics.trim(),
      'Description': description.trim(),
      'Members': members.join(','),
      'MeetingTime': meetingTime.toIso8601String(),
      'CreatorName': creatorName.trim(),
      'InviteCode': inviteCode,
    };

    final response = await _client.post(
      Uri.parse('${_apiAuth.baseUrl}/studygroups'),
      headers: _headers,
      body: json.encode(payload),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return _decodeGroup(response.body);
    }

    // Basic diagnostics to help during integration
    throw Exception(
      'Unable to create group (${response.statusCode}): ${response.body}',
    );
  }

  Future<StudyGroup> joinGroup({
    required String inviteCode,
    required String memberName,
  }) async {
    // Backend does not yet expose a join endpoint; this will 404 until the API is updated.
    final response = await _client.post(
      Uri.parse('${_apiAuth.baseUrl}/studygroups/join'),
      headers: _headers,
      body: json.encode({
        'InviteCode': inviteCode.trim(),
        'MemberName': memberName.trim(),
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return _decodeGroup(response.body);
    }

    throw Exception(
      'Unable to join group (${response.statusCode}): ${response.body}',
    );
  }

  List<Map<String, dynamic>> _asMapList(dynamic decoded) {
    if (decoded is List) {
      return decoded
          .where((e) => e is Map<String, dynamic>)
          .cast<Map<String, dynamic>>()
          .toList();
    }

    if (decoded is Map<String, dynamic>) {
      final candidate = decoded['data'] ?? decoded['items'] ?? decoded['value'];
      if (candidate is List) {
        return candidate
            .where((e) => e is Map<String, dynamic>)
            .cast<Map<String, dynamic>>()
            .toList();
      }
    }

    return const [];
  }

  StudyGroup _decodeGroup(String body) {
    final decoded = json.decode(body);
    if (decoded is Map<String, dynamic>) {
      final payload = decoded['data'] ?? decoded['item'] ?? decoded;
      if (payload is Map<String, dynamic>) {
        return StudyGroup.fromMap(payload);
      }
    }
    if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
      return StudyGroup.fromMap(decoded.first as Map<String, dynamic>);
    }
    throw Exception('Invalid study group response: $body');
  }

  Future<void> deleteGroup({
    required int groupId,
    required String creatorName,
  }) async {
    final response = await _client.delete(
      Uri.parse(
        '${_apiAuth.baseUrl}/studygroups/$groupId?creatorName=${Uri.encodeComponent(creatorName)}',
      ),
      headers: _headers,
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Unable to delete group (${response.statusCode}): ${response.body}',
      );
    }
  }

  // Verify if the current user is a member of a group
  Future<bool> verifyMembership({
    required int groupId,
    required String memberName,
  }) async {
    try {
      // Fetch the specific group
      final response = await _client.get(
        Uri.parse('${_apiAuth.baseUrl}/studygroups/$groupId'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final group = _decodeGroup(response.body);

        // Debug logging
        print('[StudyGroupService] Verifying access for group: ${group.name}');
        print('[StudyGroupService] Creator: ${group.creatorName}');
        print('[StudyGroupService] Members: ${group.members}');
        print('[StudyGroupService] Current user: ${Session.userName}');
        print('[StudyGroupService] Current ID: ${Session.userID}');

        // Allow access if user is the creator
        final currentUserName = Session.userName ?? '';
        if (group.creatorName.trim().toLowerCase() ==
            currentUserName.trim().toLowerCase()) {
          print('[StudyGroupService] Access GRANTED - User is creator');
          return true;
        }

        // Get all identifiers for current user
        final currentUserEmail = (Session.userEmail ?? '').trim().toLowerCase();
        final currentUserID = (Session.userID?.toString() ?? '').trim();

        final membersList =
            group.members
                .split(',')
                .map((m) => m.trim())
                .where((m) => m.isNotEmpty)
                .toList();

        print('[StudyGroupService] Checking membership against: $membersList');

        // Check against all user identifiers (case-insensitive for strings)
        for (final member in membersList) {
          final lowerMember = member.toLowerCase();

          // Check username match (case-insensitive)
          if (lowerMember == currentUserName.toLowerCase()) {
            print(
              '[StudyGroupService] Access GRANTED - Found username in members',
            );
            return true;
          }

          // Check ID match
          if (currentUserID.isNotEmpty && lowerMember == currentUserID) {
            print('[StudyGroupService] Access GRANTED - Found ID in members');
            return true;
          }
        }

        print('[StudyGroupService] Access DENIED - User not found in members');
        return false;
      }

      print(
        '[StudyGroupService] Failed to fetch group: ${response.statusCode}',
      );
      return false;
    } catch (e) {
      print('Error verifying membership: $e');
      return false;
    }
  }

  // Get a single group by ID
  Future<StudyGroup?> getGroupById(int groupId) async {
    try {
      final response = await _client.get(
        Uri.parse('${_apiAuth.baseUrl}/studygroups/$groupId'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return _decodeGroup(response.body);
      }

      return null;
    } catch (e) {
      print('Error fetching group: $e');
      return null;
    }
  }
}
