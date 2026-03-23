// This screen is for testing data retrieval from Azure SQL via .NET API

import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'widgets/loading_transition.dart';

// ------------------------
// Model Class
// ------------------------
class User {
  final int id;
  final String name;
  final String? profilePictureURL;

  User({required this.id, required this.name, this.profilePictureURL});

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      name: json['name'],
      profilePictureURL:
          (json['profilePictureURL'] ??
                  json['profilePictureUrl'] ??
                  json['ProfilePictureURL'])
              ?.toString(),
    );
  }

  @override
  String toString() {
    return 'User{id: $id, name: $name, profilePictureURL: $profilePictureURL}';
  }
}

// ------------------------
// Service class for API calls
// ------------------------
class UserService {
  final String baseUrl =
      'https://skileon-eyajf5bse8g3fudd.northcentralus-01.azurewebsites.net/api/users';

  // Fetch all users
  Future<List<User>> fetchUsers() async {
    final response = await http.get(Uri.parse(baseUrl));

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body);
      return data.map((json) => User.fromJson(json)).toList();
    } else {
      throw Exception('Failed to fetch users');
    }
  }

  // Add a new user (no role)
  Future<User> addUser(String name) async {
    final response = await http.post(
      Uri.parse(baseUrl),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name}),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return User.fromJson(json.decode(response.body));
    } else {
      throw Exception('Failed to add user');
    }
  }

  // Upload a profile picture file and update the user's profilePictureURL.
  // Adjust the endpoint to match your backend; this is a common pattern.
  Future<String> uploadProfilePicture({
    required int userId,
    required List<int> bytes,
    required String filename,
  }) async {
    final uri = Uri.parse('$baseUrl/$userId/profile-picture');
    final request = http.MultipartRequest('POST', uri);
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );

    final response = await request.send();
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final body = await response.stream.bytesToString();
      final jsonBody = body.isNotEmpty ? json.decode(body) : {};
      final url =
          (jsonBody['profilePictureURL'] ??
                  jsonBody['url'] ??
                  jsonBody['Location'] ??
                  '')
              .toString();
      if (url.isNotEmpty) return url;
      // If the API doesn't return a body but sets Location header
      final location = response.headers['location'];
      if (location != null && location.isNotEmpty) return location;
      throw Exception('Upload succeeded but no URL returned');
    }
    throw Exception(
      'Failed to upload profile picture (${response.statusCode})',
    );
  }

  // Update only the profile picture URL for a user (if your API supports it)
  Future<User> updateProfilePictureUrl({
    required int userId,
    required String url,
  }) async {
    final uri = Uri.parse('$baseUrl/$userId');
    final response = await http.patch(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'profilePictureURL': url}),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return User.fromJson(json.decode(response.body));
    } else {
      throw Exception('Failed to update profile picture URL');
    }
  }
}

// ------------------------
// Flutter Widget
// ------------------------
class UserScreen extends StatefulWidget {
  const UserScreen({super.key});

  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  final UserService service = UserService();
  List<User> users = [];
  bool loading = true;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    loadUsers();
  }

  void loadUsers() async {
    try {
      final fetched = await service.fetchUsers();
      setState(() {
        users = fetched;
        loading = false;
      });
    } catch (e) {
      setState(() => loading = false);
      print('Error fetching users: $e');
    }
  }

  void addSampleUser() async {
    try {
      final newUser = await service.addUser('User ${users.length + 1}');
      setState(() {
        users.add(newUser);
      });
    } catch (e) {
      print('Error adding user: $e');
    }
  }

  Future<void> _onTapAvatar(User user, int index) async {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Choose from Library'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final XFile? image = await _picker.pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 1024,
                    imageQuality: 85,
                  );
                  if (image == null) return;
                  await _uploadAndSetProfile(user, index, image);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Take Photo'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final XFile? image = await _picker.pickImage(
                    source: ImageSource.camera,
                    maxWidth: 1024,
                    imageQuality: 85,
                  );
                  if (image == null) return;
                  await _uploadAndSetProfile(user, index, image);
                },
              ),
              if ((user.profilePictureURL ?? '').isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Remove Photo'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      // Update server to clear photo (adjust to your API)
                      final updated = await service.updateProfilePictureUrl(
                        userId: user.id,
                        url: '',
                      );
                      setState(() {
                        users[index] = User(
                          id: updated.id,
                          name: updated.name,
                          profilePictureURL: updated.profilePictureURL,
                        );
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Profile photo removed'),
                          backgroundColor: theme.colorScheme.secondaryContainer,
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to remove photo: $e')),
                      );
                    }
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _uploadAndSetProfile(User user, int index, XFile image) async {
    final theme = Theme.of(context);
    try {
      final bytes = await image.readAsBytes();
      final url = await service.uploadProfilePicture(
        userId: user.id,
        bytes: bytes,
        filename: image.name,
      );
      // Persist URL on server (optional if upload already does this)
      final updated = await service.updateProfilePictureUrl(
        userId: user.id,
        url: url,
      );
      setState(() {
        users[index] = User(
          id: updated.id,
          name: updated.name,
          profilePictureURL: updated.profilePictureURL,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Profile photo updated'),
          backgroundColor: theme.colorScheme.secondaryContainer,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Users')),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1E3A8A),
              const Color(0xFF3B82F6),
              const Color(0xFF8B5CF6),
            ],
          ),
        ),
        child: SafeArea(
          child: LoadingTransition(
            isLoading: loading,
            child:
                users.isEmpty
                    ? const Center(
                      child: Text(
                        'No users found',
                        style: TextStyle(color: Colors.white),
                      ),
                    )
                    : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        final user = users[index];
                        final String? photo = user.profilePictureURL;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: SizedBox(
                            height: 80,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: 10,
                                  sigmaY: 10,
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => _onTapAvatar(user, index),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.15),
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.white.withOpacity(0.3),
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withOpacity(0.1),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          GestureDetector(
                                            onTap: () =>
                                                _onTapAvatar(user, index),
                                            child: CircleAvatar(
                                              radius: 28,
                                              backgroundColor:
                                                  Colors.white
                                                      .withOpacity(0.3),
                                              backgroundImage:
                                                  (photo != null &&
                                                          photo.isNotEmpty)
                                                      ? NetworkImage(photo)
                                                      : null,
                                              child: (photo == null ||
                                                      photo.isEmpty)
                                                  ? const Icon(
                                                    Icons.person,
                                                    size: 28,
                                                    color: Colors.white,
                                                  )
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  user.name,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.white,
                                                      ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  'ID: ${user.id}',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: Colors.white
                                                            .withOpacity(0.7),
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Icon(
                                            Icons.chevron_right,
                                            color: Colors.white
                                                .withOpacity(0.7),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: addSampleUser,
        child: const Icon(Icons.add),
      ),
    );
  }
}
