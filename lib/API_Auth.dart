import 'dart:convert';
import 'package:http/http.dart' as http;

class APIAuth {
  final String baseUrl =
      'https://skileon-eyajf5bse8g3fudd.northcentralus-01.azurewebsites.net/api';

  /// --------------------------
  /// SIGN IN
  /// --------------------------
  Future<Map<String, dynamic>> signIn(String email, String password) async {
    try {
      final uri = Uri.parse('$baseUrl/users/login');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      if (response.statusCode == 401) {
        throw Exception('Unauthorized (401): invalid email or password');
      }
      throw Exception(
        'Sign in failed (${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      throw Exception('Network/login error: $e');
    }
  }

  /// --------------------------
  /// SIGN UP
  /// --------------------------
  Future<Map<String, dynamic>> signUp(
    String email,
    String name,
    String password, {
    int? skillID,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/users'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'email': email, 
        'name': name, 
        'password': password,
        if (skillID != null) 'SkillId': skillID, // Try SkillId with capital S and d
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to sign up: ${response.body}');
    }
  }

  /// --------------------------
  /// UPDATE PROFILE
  /// --------------------------
  Future<Map<String, dynamic>> updateProfile({
    required int userID,
    String? bio,
    int? skillID,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/users/$userID');
      final headers = {'Content-Type': 'application/json'};

      // Build request body
      final Map<String, dynamic> bodyMap = {};
      if (bio != null && bio.isNotEmpty) {
        bodyMap['bio'] = bio;
      }
      if (skillID != null) {
        bodyMap['SkillId'] = skillID;
      }

      if (bodyMap.isEmpty) {
        print('DEBUG: No fields to update');
        return {'message': 'No fields to update'};
      }

      final body = json.encode(bodyMap);
      print('DEBUG: updateProfile called with URI: $uri');
      print('DEBUG: Request body: $body');

      http.Response response;

      // Try POST first (some backends use POST for updates)
      print('DEBUG: Trying POST to: $uri');
      response = await http
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 15));

      print('DEBUG: POST response status: ${response.statusCode}');
      print('DEBUG: POST response body: ${response.body}');

      // If POST returns 405, try PATCH
      if (response.statusCode == 405) {
        print('DEBUG: Got 405 on POST, trying PATCH');
        response = await http
            .patch(uri, headers: headers, body: body)
            .timeout(const Duration(seconds: 15));

        print('DEBUG: PATCH response status: ${response.statusCode}');
        print('DEBUG: PATCH response body: ${response.body}');
      }

      // If PATCH returns 405, try PUT
      if (response.statusCode == 405) {
        print('DEBUG: Got 405 on PATCH, trying PUT');
        response = await http
            .put(uri, headers: headers, body: body)
            .timeout(const Duration(seconds: 15));

        print('DEBUG: PUT response status: ${response.statusCode}');
        print('DEBUG: PUT response body: ${response.body}');
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        print('DEBUG: Profile updated successfully');
        return json.decode(response.body) as Map<String, dynamic>;
      }
      
      if (response.statusCode == 404) {
        throw Exception('User not found (404)');
      }
      
      throw Exception(
        'Failed to update profile (${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      print('DEBUG: Update profile error: $e');
      throw Exception('Update profile error: $e');
    }
  }

  /// --------------------------
  /// GET POSTS
  /// --------------------------
  Future<List<Map<String, dynamic>>> getPosts() async {
    final response = await http.get(Uri.parse('$baseUrl/posts'));

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      final posts = data.map((item) => item as Map<String, dynamic>).toList();

      // Debug: Print first post's fields
      if (posts.isNotEmpty) {
        print('DEBUG getPosts: First post keys: ${posts[0].keys.toList()}');
        print(
          'DEBUG getPosts: attachmentURL value: ${posts[0]['attachmentURL']}',
        );
        print('DEBUG getPosts: Full first post: ${posts[0]}');
      }

      return posts;
    } else {
      throw Exception('Failed to load posts: ${response.body}');
    }
  }

  /// --------------------------
  /// CREATE POST
  /// --------------------------
  Future<Map<String, dynamic>> createPost(
    int userID,
    String title,
    String description, {
    String? attachmentURL,
    int? skillId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/posts'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'userID': userID,
        'title': title,
        'description': description,
        if (attachmentURL != null) 'attachmentURL': attachmentURL,
        if (skillId != null) 'SkillId': skillId,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to create post: ${response.body}');
    }
  }

  /// Upload file attachment to existing post and return the URL
  Future<String> uploadPostAttachment({
    required int postId,
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      // Upload to specific post endpoint
      final uri = Uri.parse('$baseUrl/posts/upload/$postId');
      final request = http.MultipartRequest('POST', uri);
      request.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 60),
      );

      print('DEBUG: Response status: ${response.statusCode}');

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = await response.stream.bytesToString();
        print('DEBUG: Raw response body: "$body"');
        print('DEBUG: Body length: ${body.length}');

        // Just return the body as-is - don't do any parsing
        final url = body.trim();
        print('DEBUG: Trimmed URL: "$url"');

        if (url.isEmpty) {
          print('DEBUG: ERROR - Body is empty!');
          throw Exception('Upload succeeded but response body is empty');
        }

        print('DEBUG: SUCCESS - Returning URL: $url');
        return url;
      } else {
        final body = await response.stream.bytesToString();
        throw Exception(
          'Failed to upload attachment (${response.statusCode}): $body',
        );
      }
    } catch (e) {
      print('DEBUG: Exception in uploadPostAttachment: $e');
      throw Exception('Attachment upload error: $e');
    }
  }

  /// Upload file attachment to existing service request and return the URL
  Future<String> uploadServiceRequestAttachment({
    required int connectionId,
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      // Upload to specific service request endpoint (same Azure Blob Storage)
      final uri = Uri.parse('$baseUrl/servicerequests/upload/$connectionId');
      final request = http.MultipartRequest('POST', uri);
      request.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 60),
      );

      print('DEBUG ServiceRequest: Response status: ${response.statusCode}');

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = await response.stream.bytesToString();
        print('DEBUG ServiceRequest: Raw response body: "$body"');

        final url = body.trim();
        print('DEBUG ServiceRequest: Trimmed URL: "$url"');

        if (url.isEmpty) {
          throw Exception('Upload succeeded but response body is empty');
        }

        print('DEBUG ServiceRequest: SUCCESS - Returning URL: $url');
        return url;
      } else {
        final body = await response.stream.bytesToString();
        throw Exception(
          'Failed to upload attachment (${response.statusCode}): $body',
        );
      }
    } catch (e) {
      print('DEBUG ServiceRequest: Exception in uploadServiceRequestAttachment: $e');
      throw Exception('Attachment upload error: $e');
    }
  }

  /// --------------------------
  /// GET PROFILE
  /// --------------------------
  Future<Map<String, dynamic>> getProfile(int userID) async {
    final response = await http.get(Uri.parse('$baseUrl/users/$userID'));

    if (response.statusCode == 200) {
      final Map<String, dynamic> data = json.decode(response.body);

      // If profilePictureURL exists, request a fresh SAS URL from backend
      if (data['profilePictureURL'] != null &&
          data['profilePictureURL'].toString().isNotEmpty) {
        try {
          final freshUrl = await getProfilePictureUrl(userID);
          if (freshUrl.isNotEmpty) {
            data['profilePictureURL'] = freshUrl;
          }
        } catch (e) {
          print('DEBUG: Failed to get fresh profile picture URL: $e');
        }
      }

      return data;
    } else if (response.statusCode == 404) {
      // No profile found; return empty map so UI can show placeholders
      return <String, dynamic>{};
    } else {
      throw Exception('Failed to load profile: ${response.body}');
    }
  }

  /// Get a fresh SAS URL for the user's profile picture
  Future<String> getProfilePictureUrl(int userID) async {
    try {
      final uri = Uri.parse('$baseUrl/users/$userID/profile-picture-url');
      final response = await http.get(uri).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        final url =
            (decoded['profilePictureSasUrl'] ??
                    decoded['profilePictureURL'] ??
                    decoded['url'] ??
                    '')
                .toString();
        if (url.isNotEmpty) {
          return url;
        }
      }
      return '';
    } catch (e) {
      print('DEBUG: Error fetching profile picture URL: $e');
      return '';
    }
  }

  /// --------------------------
  /// GET USER BY ID
  /// --------------------------
  Future<Map<String, dynamic>> getUser(int userID) async {
    final response = await http.get(Uri.parse('$baseUrl/users/$userID'));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 404) {
      // User not found
      return <String, dynamic>{};
    } else {
      throw Exception('Failed to load user: ${response.body}');
    }
  }

  /// Convenience: get user's display name by ID
  Future<String> getUserName(int userID) async {
    try {
      final user = await getUser(userID);

      // Check if we got a valid user response
      if (user.isEmpty) {
        print('DEBUG: User $userID not found (empty response)');
        return 'User $userID';
      }

      // Try different name field variations
      final String? name =
          user['name'] ??
          user['Name'] ??
          user['userName'] ??
          user['UserName'] ??
          user['displayName'] ??
          user['DisplayName'];

      if (name != null && name.toString().trim().isNotEmpty) {
        print('DEBUG: Found name for user $userID: $name');
        return name.toString().trim();
      }

      print('DEBUG: No name found for user $userID, got keys: ${user.keys}');
      return 'User $userID';
    } catch (e) {
      print('DEBUG: Error fetching user name for $userID: $e');
      return 'User $userID';
    }
  }

  /// --------------------------
  /// PROFILE PICTURE UPLOAD/UPDATE
  /// --------------------------
  Future<String> uploadProfilePicture({
    required int userID,
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/users/$userID/profile-picture');
      final request = http.MultipartRequest('POST', uri);
      request.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 30),
      );

      print('DEBUG: Upload response status: ${response.statusCode}');

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = await response.stream.bytesToString();
        print('DEBUG: Upload response body: $body');

        // Try to extract URL from response body
        if (body.isNotEmpty) {
          try {
            final decoded = json.decode(body);
            final url =
                (decoded['profilePictureSasUrl'] ??
                        decoded['profilePictureURL'] ??
                        decoded['url'] ??
                        decoded['Location'] ??
                        '')
                    .toString();
            if (url.isNotEmpty) {
              print('DEBUG: Successfully uploaded profile picture. URL: $url');
              return url;
            }
          } catch (e) {
            print('DEBUG: Failed to parse upload response: $e');
          }
        }

        // Fallback: check location header
        final location = response.headers['location'];
        if (location != null && location.isNotEmpty) {
          print('DEBUG: Using location header: $location');
          return location;
        }

        // If upload succeeded but no URL, fetch the updated user profile
        print(
          'DEBUG: Upload succeeded but no URL in response. Fetching updated profile...',
        );
        try {
          final user = await getUser(userID);
          final photoUrl =
              (user['profilePictureURL'] ?? user['profilePictureUrl'] ?? '')
                  .toString();
          if (photoUrl.isNotEmpty) {
            print('DEBUG: Retrieved URL from profile: $photoUrl');
            return photoUrl;
          }
        } catch (e) {
          print('DEBUG: Failed to fetch profile after upload: $e');
        }

        throw Exception('Upload succeeded but no URL returned in response');
      } else if (response.statusCode == 404) {
        throw Exception('User not found (404)');
      } else if (response.statusCode == 400) {
        final body = await response.stream.bytesToString();
        throw Exception('Bad request (400): $body');
      } else {
        final body = await response.stream.bytesToString();
        throw Exception(
          'Failed to upload profile picture (${response.statusCode}): $body',
        );
      }
    } catch (e) {
      throw Exception('Upload error: $e');
    }
  }

  Future<Map<String, dynamic>> updateProfilePictureUrl({
    required int userID,
    required String url,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/users/$userID');
      final headers = {'Content-Type': 'application/json'};
      final body = json.encode({'profilePictureURL': url});

      http.Response response;

      // Some backends do not allow PATCH; fall back to PUT if we hit 405.
      response = await http
          .patch(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 405) {
        response = await http
            .put(uri, headers: headers, body: body)
            .timeout(const Duration(seconds: 15));
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        print('DEBUG: Profile picture URL updated successfully');
        return json.decode(response.body) as Map<String, dynamic>;
      }
      if (response.statusCode == 404) {
        throw Exception('User not found (404)');
      }
      throw Exception(
        'Failed to update profile picture URL (${response.statusCode}): ${response.body}',
      );
    } catch (e) {
      throw Exception('Update profile picture URL error: $e');
    }
  }

  /// --------------------------
  /// COMMENTS
  /// --------------------------
  /// Get comments for a given post
  Future<List<Map<String, dynamic>>> getComments(int postId) async {
    // Try several possible endpoints/response shapes to be compatible with different backends
    final response = await http.get(
      Uri.parse('$baseUrl/comments/post/$postId'),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      return (json.decode(response.body) as List).cast<Map<String, dynamic>>();
    }

    throw Exception(
      'Failed to load comments for post $postId (${response.statusCode})',
    );
  }

  Future<Map<String, dynamic>> createComment(
    int postId,
    int userID,
    String commentText,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/comments'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'postId': postId,
        'userID': userID,
        'commentText': commentText,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return json.decode(response.body);
    }
    throw Exception('Failed to create comment');
  }
}
