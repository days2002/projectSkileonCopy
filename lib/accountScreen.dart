import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:image_picker/image_picker.dart';
import 'API_Auth.dart';
import 'session.dart';
import 'SignInScreen.dart';
import 'widgets/loading_transition.dart';
import 'models/service_request.dart';

class AccountScreen extends StatefulWidget {
  final int userID;
  final String userName;

  const AccountScreen({
    super.key,
    required this.userID,
    required this.userName,
  });

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final APIAuth api = APIAuth();
  final ImagePicker _picker = ImagePicker();
  late Future<Map<String, dynamic>> _profileFuture;
  bool _uploading = false;
  SkillCategory? _selectedSkill;
  late TextEditingController _bioController;
  String _currentBio = 'Bio (coming soon)';

  void _logout() {
    Session.clear();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const SignInScreen()),
      (route) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    _bioController = TextEditingController();
    _profileFuture = api.getProfile(widget.userID);
  }

  @override
  void dispose() {
    _bioController.dispose();
    super.dispose();
  }

  void _refreshProfile() {
    setState(() {
      _profileFuture = api.getProfile(widget.userID);
    });
  }

  String? _extractPhotoUrl(Map<String, dynamic>? profile) {
    if (profile == null) return null;
    final dynamic url =
        profile['profilePictureURL'] ??
        profile['profilePictureUrl'] ??
        profile['ProfilePictureURL'] ??
        profile['photoUrl'] ??
        profile['photoURL'];
    if (url == null) return null;
    final s = url.toString().trim();
    return s.isEmpty ? null : s;
  }

  Future<void> _onAvatarTap() async {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Choose from library'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUpload(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Take photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUpload(ImageSource.camera);
                },
              ),
              if (mounted)
                ListTile(
                  leading: const Icon(Icons.refresh),
                  title: const Text('Refresh photo'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _refreshProfile();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    final theme = Theme.of(context);
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (file == null) return;

      setState(() => _uploading = true);
      final bytes = await file.readAsBytes();
      await api.uploadProfilePicture(
        userID: widget.userID,
        bytes: bytes,
        filename: file.name,
      );
      _refreshProfile();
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
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  void _showEditProfileDialog() {
    // Load current bio into the controller
    _bioController.text = _currentBio == 'Bio (coming soon)' ? '' : _currentBio;
    
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Profile'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Bio:'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _bioController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Tell us about yourself',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Select your skill:'),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButton<SkillCategory>(
                        isExpanded: true,
                        value: _selectedSkill,
                        hint: const Text('Select a skill'),
                        underline: const SizedBox(),
                        items: SkillCategory.allSkills
                            .map<DropdownMenuItem<SkillCategory>>(
                              (skill) => DropdownMenuItem<SkillCategory>(
                                value: skill,
                                child: Text('${skill.icon} ${skill.name}'),
                              ),
                            )
                            .toList(),
                        onChanged: (SkillCategory? skill) {
                          setDialogState(() {
                            _selectedSkill = skill;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    try {
                      await api.updateProfile(
                        userID: widget.userID,
                        bio: _bioController.text.isNotEmpty ? _bioController.text : null,
                        skillID: _selectedSkill?.id,
                      );
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Profile updated')),
                        );
                        _refreshProfile();
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to update: $e')),
                        );
                      }
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.userName}\'s Account'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: _showEditProfileDialog,
            tooltip: 'Edit Profile',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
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
        constraints: const BoxConstraints.expand(),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _profileFuture,
          builder: (context, snapshot) {
            final isLoading =
                snapshot.connectionState == ConnectionState.waiting;

            return LoadingTransition(
              isLoading: isLoading,
              child: snapshot.hasError
                  ? Center(
                    child: Text(
                      'Error loading profile: ${snapshot.error}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  )
                  : _buildProfileContent(snapshot.data),
            );
          },
        ),
      ),
    );
  }

  Widget _buildProfileContent(Map<String, dynamic>? profileData) {
    if (profileData == null || profileData.isEmpty) {
      // No profile yet; show placeholders but correct name + userID
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _UserInfo(
                userName: widget.userName,
                userId: widget.userID,
                organization: 'Organization (coming soon)',
                bio: 'Bio (coming soon)',
                photoUrl: null,
                onAvatarTap: _onAvatarTap,
                uploading: _uploading,
              ),
              const SizedBox(height: 30),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  "User's Posts",
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: api.getPosts(),
                builder: (context, snap) {
                  final isPostsLoading =
                      snap.connectionState == ConnectionState.waiting;

                  return LoadingTransition(
                    isLoading: isPostsLoading,
                    child: snap.hasError
                        ? Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'Error loading posts: ${snap.error}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                        : _buildPostsList(snap.data),
                  );
                },
              ),
            ],
          ),
        ),
      );
    }

    // Validate that the profile belongs to the current userID
    final dynamic rawId = profileData['userID'] ??
        profileData['userId'] ??
        profileData['UserId'];
    final int? profileUserId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');

    // Always show the passed-in name for now; placeholders for bio/org
    final String bio = (profileData['bio'] ?? profileData['Bio'] ?? 'Bio (coming soon)').toString();
    final String? photoUrl = _extractPhotoUrl(profileData);

    // Update state with current bio
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _currentBio != bio) {
        setState(() {
          _currentBio = bio;
        });
      }
    });

    // Extract skill from profile data
    final dynamic rawSkillId = profileData['skillId'] ?? 
        profileData['skillID'] ?? 
        profileData['SkillID'] ??
        profileData['SkillId'];
    final int? skillId =
        rawSkillId is int ? rawSkillId : int.tryParse(rawSkillId?.toString() ?? '');
    final SkillCategory? skill =
        skillId != null ? SkillCategory.getById(skillId) : null;

    // Always update selected skill based on profile data
    if (_selectedSkill != skill) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _selectedSkill = skill;
          });
        }
      });
    }

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          children: [
            // If mismatch, still show current user info but note mismatch
            if (profileUserId != null && profileUserId != widget.userID)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Profile userID (${profileUserId}) does not match current userID (${widget.userID}). Showing current info.',
                  style: const TextStyle(color: Colors.yellow),
                  textAlign: TextAlign.center,
                ),
              ),
            _UserInfo(
              userName: widget.userName,
              userId: widget.userID,
              organization: 'Connected to Polytechnic University of Puerto Rico',
              bio: bio,
              photoUrl: photoUrl,
              onAvatarTap: _onAvatarTap,
              uploading: _uploading,
              selectedSkill: _selectedSkill,
            ),
            const SizedBox(height: 30),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                "User's Posts",
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 15),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: api.getPosts(),
              builder: (context, snap) {
                final isPostsLoading =
                    snap.connectionState == ConnectionState.waiting;

                return LoadingTransition(
                  isLoading: isPostsLoading,
                  child: snap.hasError
                      ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Error loading posts: ${snap.error}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                      : _buildPostsList(snap.data),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostsList(List<Map<String, dynamic>>? data) {
    final allPosts = data ?? const [];
    final userPosts = allPosts.where((p) {
      final dynamic rawId =
          p['userID'] ?? p['userId'] ?? p['UserId'] ?? p['Id'];
      final int? pid =
          rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      return pid == widget.userID;
    }).toList();

    if (userPosts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Center(
          child: Text(
            'No posts yet.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.white.withOpacity(0.7),
              fontSize: 16,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: GridView.count(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.0,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: userPosts.map((p) {
          final String title = (p['title'] ?? 'No Title').toString();
          final String description = (p['description'] ?? '').toString();
          return _RecentPost(
            userName: widget.userName,
            title: title,
            description: description,
          );
        }).toList(),
      ),
    );
  }
}

class _UserInfo extends StatelessWidget {
  final String userName;
  final int userId;
  final String organization;
  final String bio;
  final String? photoUrl;
  final VoidCallback? onAvatarTap;
  final bool uploading;
  final SkillCategory? selectedSkill;

  const _UserInfo({
    required this.userName,
    required this.userId,
    required this.organization,
    required this.bio,
    required this.photoUrl,
    required this.onAvatarTap,
    required this.uploading,
    this.selectedSkill,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          GestureDetector(
            onTap: onAvatarTap,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white.withOpacity(0.3),
                  backgroundImage:
                      (photoUrl != null && photoUrl!.isNotEmpty)
                          ? NetworkImage(photoUrl!)
                          : null,
                  child:
                      (photoUrl == null || photoUrl!.isEmpty)
                          ? Text(
                            userName.isNotEmpty
                                ? userName[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              fontSize: 32,
                              color: Colors.white,
                            ),
                          )
                          : null,
                ),
                if (uploading)
                  const SizedBox(
                    width: 48,
                    height: 48,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            userName,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'User ID: $userId',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            organization,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.85),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            bio,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.85),
            ),
          ),
          const SizedBox(height: 12),
          if (selectedSkill != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${selectedSkill!.icon} ${selectedSkill!.name}',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _RecentPost extends StatelessWidget {
  final String userName;
  final String title;
  final String description;

  const _RecentPost({
    required this.userName,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {},
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withOpacity(0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.8),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
