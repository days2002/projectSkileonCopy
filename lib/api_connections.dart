import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'API_Auth.dart';

class APIConnections {
  static final APIConnections _instance = APIConnections._internal();
  factory APIConnections() => _instance;
  APIConnections._internal();

  Future<http.Response> _getWithFallback(
    List<Uri> uris,
    Map<String, String> headers,
  ) async {
    http.Response? lastResponse;

    for (final uri in uris) {
      final response = await http.get(uri, headers: headers);
      if (response.statusCode == 404 || response.statusCode == 405) {
        lastResponse = response;
        continue;
      }
      return response;
    }

    return lastResponse ??
        http.Response('No endpoints attempted', 500, request: null);
  }

  Future<http.Response> _postJsonWithFallback(
    List<Uri> uris,
    Map<String, String> headers,
    Map<String, dynamic> body,
  ) async {
    http.Response? lastResponse;

    for (final uri in uris) {
      final response = await http.post(
        uri,
        headers: headers,
        body: json.encode(body),
      );
      if (response.statusCode == 404 || response.statusCode == 405) {
        lastResponse = response;
        continue;
      }
      return response;
    }

    return lastResponse ??
        http.Response('No endpoints attempted', 500, request: null);
  }

  Future<Map<String, String>> _getHeaders() async {
    return {
      'Content-Type': 'application/json',
      // Add Authorization later if needed
      // 'Authorization': 'Bearer YOUR_TOKEN'
    };
  }

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();
    final uri = Uri.parse('${apiAuth.baseUrl}/users');

    final response = await http.get(uri, headers: headers);

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    } else {
      throw Exception(
        'Get all users failed: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<Map<String, dynamic>> sendConnectionRequest({
    required int senderId,
    required int receiverId,
    String? message,
  }) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final body = {
      'userA_ID': senderId,
      'userB_ID': receiverId,
      if (message != null && message.trim().isNotEmpty)
        'message': message.trim(),
    };

    final uris = <Uri>[
      Uri.parse('${apiAuth.baseUrl}/connections'),
      Uri.parse('${apiAuth.baseUrl}/connections/request'),
    ];

    print(
      'DEBUG: Sending connection request to: ${uris.map((u) => u.toString()).join(', ')}',
    );
    print('DEBUG: Body: ${json.encode(body)}');

    final response = await _postJsonWithFallback(uris, headers, body);

    print('DEBUG: Response status: ${response.statusCode}');
    print('DEBUG: Response body: ${response.body}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      return json.decode(response.body);
    } else {
      throw Exception(
        'Send connection failed: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getPendingReceivedRequests(
    int userId,
  ) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.get(
      Uri.parse('${apiAuth.baseUrl}/connections/pending/received/$userId'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    } else {
      throw Exception(
        'Failed to fetch received requests: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getPendingSentRequests(int userId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.get(
      Uri.parse('${apiAuth.baseUrl}/connections/pending/sent/$userId'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    } else {
      throw Exception(
        'Failed to fetch sent requests: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<void> acceptConnectionRequest(int connectionId, int userId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.put(
      Uri.parse('${apiAuth.baseUrl}/connections/$connectionId/accept'),
      headers: headers,
      body: userId.toString(),
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Accept failed: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<void> removeConnection(int connectionId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final uri = Uri.parse(
      '${apiAuth.baseUrl}/connections/$connectionId',
    ); // adjust route as per backend

    final response = await http.delete(uri, headers: headers);

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Failed to remove connection: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<void> rejectConnectionRequest(int connectionId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.delete(
      Uri.parse('${apiAuth.baseUrl}/connections/$connectionId'),
      headers: headers,
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Reject failed: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getMyConnections(int userId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final uris = <Uri>[
      Uri.parse('${apiAuth.baseUrl}/connections/user/$userId'),
      Uri.parse('${apiAuth.baseUrl}/connections/$userId'),
      Uri.parse('${apiAuth.baseUrl}/connections?userId=$userId'),
    ];

    final response = await _getWithFallback(uris, headers);

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.cast<Map<String, dynamic>>();
    } else {
      throw Exception(
        'Failed to fetch connections: ${response.statusCode} - ${response.body}',
      );
    }
  }

  // ==================== SERVICE REQUEST METHODS ====================

  /// Get all open service requests (where UserB_Id = 0)
  Future<List<Map<String, dynamic>>> getOpenServiceRequests() async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.get(
      Uri.parse('${apiAuth.baseUrl}/servicerequests'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      final allRequests = data.cast<Map<String, dynamic>>();

      // Filter for open requests (UserB_Id is null or 0)
      return allRequests.where((request) {
        final userBId = request['userB_Id'] ?? request['UserB_Id'];
        return userBId == null || userBId == 0;
      }).toList();
    } else {
      throw Exception(
        'Failed to fetch open service requests: ${response.statusCode} - ${response.body}',
      );
    }
  }

  /// Get open service requests filtered by skill ID
  Future<List<Map<String, dynamic>>> getOpenServiceRequestsBySkill(
    int skillId,
  ) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.get(
      Uri.parse('${apiAuth.baseUrl}/servicerequests'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      final allRequests = data.cast<Map<String, dynamic>>();

      // Filter for open requests with matching skill
      return allRequests.where((request) {
        final userBId = request['userB_Id'] ?? request['UserB_Id'];
        final skillsNeeded = request['skillsNeeded'] ?? request['SkillsNeeded'];
        final isOpen = userBId == null || userBId == 0;
        final matchesSkill = skillsNeeded == skillId.toString();
        return isOpen && matchesSkill;
      }).toList();
    } else {
      throw Exception(
        'Failed to fetch service requests for skill: ${response.statusCode} - ${response.body}',
      );
    }
  }

  /// Get service requests created by the current user
  Future<List<Map<String, dynamic>>> getMyServiceRequests(int userId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.get(
      Uri.parse('${apiAuth.baseUrl}/servicerequests'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      final allRequests = data.cast<Map<String, dynamic>>();

      // Filter for requests created by this user (UserA_Id matches)
      return allRequests.where((request) {
        final userAId = request['userA_Id'] ?? request['UserA_Id'];
        return userAId == userId;
      }).toList();
    } else {
      print('Failed to fetch service requests: ${response.statusCode}');
      return [];
    }
  }

  /// Get service requests the user is working on (as UserB)
  Future<List<Map<String, dynamic>>> getMyActiveServiceRequests(
    int userId,
  ) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.get(
      Uri.parse('${apiAuth.baseUrl}/servicerequests'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      final allRequests = data.cast<Map<String, dynamic>>();

      // Filter for requests where this user is helping (UserB_Id matches)
      return allRequests.where((request) {
        final userBId = request['userB_Id'] ?? request['UserB_Id'];
        return userBId == userId;
      }).toList();
    } else {
      print('Failed to fetch active service requests: ${response.statusCode}');
      return [];
    }
  }

  /// Create a new service request
  Future<Map<String, dynamic>> createServiceRequest({
    required int userId,
    required String title,
    required String description,
    required int skillId,
  }) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    // Match the ServiceRequestDto structure expected by backend
    final body = {
      'UserA_Id': userId,
      'UserB_Id': null, // Nullable in backend, send null instead of 0
      'Title': title,
      'Description': description,
      'SkillsNeeded': skillId.toString(), // Backend expects string (NVARCHAR)
      'Status': 'Open',
      'Since':
          DateTime.now().toUtc().toIso8601String(), // Required field in DTO
    };

    print('📦 Request Body: ${json.encode(body)}');

    final response = await http.post(
      Uri.parse('${apiAuth.baseUrl}/servicerequests'),
      headers: headers,
      body: json.encode(body),
    );

    print('🔍 Response Status: ${response.statusCode}');
    print('🔍 Response Headers: ${response.headers}');
    print('🔍 Response Body: ${response.body}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      try {
        return json.decode(response.body);
      } catch (e) {
        print('❌ Failed to parse response: $e');
        print('Raw response: ${response.body}');
        throw Exception('Failed to parse server response: $e');
      }
    } else {
      print('❌ Request failed with status ${response.statusCode}');
      print('❌ Error body: ${response.body}');

      // Try to parse error details if available
      try {
        final errorData = json.decode(response.body);
        print('❌ Error details: $errorData');
      } catch (e) {
        print('❌ Could not parse error response as JSON');
      }

      throw Exception(
        'Failed to create service request: ${response.statusCode}${response.body.isNotEmpty ? ' - ${response.body}' : ''}',
      );
    }
  }

  /// Accept a service request (user becomes UserB and status changes to "In Progress")
  Future<Map<String, dynamic>> acceptServiceRequest({
    required int requestId,
    required int userId,
  }) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final body = {'requestId': requestId, 'userB_Id': userId};

    final response = await http.put(
      Uri.parse('${apiAuth.baseUrl}/servicerequests/accept'),
      headers: headers,
      body: json.encode(body),
    );

    if (response.statusCode == 200 || response.statusCode == 204) {
      return response.statusCode == 200
          ? json.decode(response.body)
          : {'success': true};
    } else {
      throw Exception(
        'Failed to accept service request: ${response.statusCode} - ${response.body}',
      );
    }
  }

  /// Complete a service request (status changes to "Completed")
  Future<void> completeServiceRequest(int requestId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final body = {'requestId': requestId, 'status': 'Completed'};

    final response = await http.put(
      Uri.parse('${apiAuth.baseUrl}/servicerequests/complete'),
      headers: headers,
      body: json.encode(body),
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Failed to complete service request: ${response.statusCode} - ${response.body}',
      );
    }
  }

  /// Delete/cancel a service request
  Future<void> deleteServiceRequest(int requestId) async {
    final apiAuth = APIAuth();
    final headers = await _getHeaders();

    final response = await http.delete(
      Uri.parse('${apiAuth.baseUrl}/servicerequests/$requestId'),
      headers: headers,
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Failed to delete service request: ${response.statusCode} - ${response.body}',
      );
    }
  }
}
