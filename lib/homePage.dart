import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:ui';
import 'app_constants.dart';
import 'PostPage.dart';
import 'SignInScreen.dart';
import 'AccountScreen.dart';
import 'serviceRequestScreen.dart';
import 'service_requests_list.dart';
import 'studyGroup.dart';
import 'API_Auth.dart';
import 'PostDetailPage.dart';
import 'session.dart';
import 'SettingsScreen.dart';
import 'search_users_screen.dart'; // ← Added to open real search bar
import 'discussions_screen.dart';
import 'people_screen.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  // Removed unused StudyGroup key
  int currentTab = 0;
  List<Map<String, dynamic>> allPosts = [];
  Timer? _refreshTimer;
  Set<String> dismissedPostKeys = {};
  bool _isRefreshing = false;
  late AnimationController _refreshAnimationController;
  late Animation<double> _refreshAnimation;

  @override
  void initState() {
    super.initState();
    _refreshAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _refreshAnimation = CurvedAnimation(
      parent: _refreshAnimationController,
      curve: Curves.easeInOut,
    );
    fetchPosts();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _refreshAnimationController.dispose();
    super.dispose();
  }

  void _startAutoRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkForNewPosts();
    });
  }

  Future<void> _checkForNewPosts() async {
    if (_isRefreshing || !mounted) return;

    try {
      final api = APIAuth();
      final fetched = await api.getPosts();

      final newIds =
          fetched
              .map((p) => p['postID'] ?? p['postId'] ?? p['PostId'])
              .where((id) => id != null)
              .toSet();

      final oldIds =
          allPosts
              .map((p) => p['postID'] ?? p['postId'] ?? p['PostId'])
              .where((id) => id != null)
              .toSet();

      if (newIds.difference(oldIds).isNotEmpty) {
        // Automatically refresh with animation
        await _animatedRefresh();
      }
    } catch (e) {
      print('Error checking for new posts: $e');
    }
  }

  Future<void> _animatedRefresh() async {
    if (_isRefreshing || !mounted) return;

    if (mounted) {
      setState(() {
        _isRefreshing = true;
      });
    }

    try {
      _refreshAnimationController.forward(from: 0.0);
      await fetchPosts();
    } catch (e) {
      print('Error during animated refresh: $e');
    }

    if (mounted) {
      setState(() {
        _isRefreshing = false;
      });
    }
  }

  Future<void> fetchPosts() async {
    try {
      final api = APIAuth();
      final fetched = await api.getPosts();

      final Set<int> userIds = {};
      for (final p in fetched) {
        final dynamic rawUserId = p['userID'] ?? p['userId'] ?? p['UserId'];
        final int? uid =
            rawUserId is int
                ? rawUserId
                : int.tryParse(rawUserId?.toString() ?? '');
        if (uid != null) userIds.add(uid);
      }

      print('DEBUG: Fetching names for ${userIds.length} unique users');

      final Map<int, String> nameById = {};
      final Map<int, String> photoUrlById = {};

      await Future.wait(
        userIds.map((uid) async {
          try {
            final name = await api.getUserName(uid);
            nameById[uid] = name;

            // Fetch profile picture for this user
            final userProfile = await api.getProfile(uid);
            final photoUrl =
                (userProfile['profilePictureURL'] ??
                        userProfile['profilePictureUrl'] ??
                        userProfile['ProfilePictureURL'] ??
                        userProfile['photoUrl'] ??
                        userProfile['photoURL'])
                    ?.toString() ??
                '';
            if (photoUrl.isNotEmpty) {
              photoUrlById[uid] = photoUrl;
            }

            print(
              'DEBUG: User $uid -> "$name", photo: ${photoUrl.isNotEmpty ? "yes" : "no"}',
            );
          } catch (e) {
            print('DEBUG: Error fetching user $uid: $e');
            nameById[uid] = 'Unknown';
          }
        }),
      );

      if (mounted) {
        setState(() {
          allPosts =
              fetched.map((p) {
                final dynamic rawUserId =
                    p['userID'] ?? p['userId'] ?? p['UserId'];
                final int? uid =
                    rawUserId is int
                        ? rawUserId
                        : int.tryParse(rawUserId?.toString() ?? '');
                final String userName =
                    uid != null ? nameById[uid] ?? 'Unknown' : 'Unknown';
                final String? photoUrl = uid != null ? photoUrlById[uid] : null;
                return {
                  ...p,
                  'userName': userName,
                  if (photoUrl != null) 'userPhotoUrl': photoUrl,
                };
              }).toList();
        });
      }
    } catch (e) {
      print('Error fetching posts: $e');
    }
  }

  List<Map<String, dynamic>> getRecentActivity() {
    final currentUserId = Session.userID;
    if (currentUserId == null) return [];

    return allPosts.where((post) {
      final dynamic rawUserId =
          post['userID'] ?? post['userId'] ?? post['UserId'];
      final int? postUserId =
          rawUserId is int
              ? rawUserId
              : int.tryParse(rawUserId?.toString() ?? '');

      final isUserPost = postUserId == currentUserId;

      final likes = post['likes'];
      final hasUserInteraction =
          likes is List ? likes.contains(currentUserId) : false;

      return isUserPost || hasUserInteraction;
    }).toList();
  }

  List<Map<String, dynamic>> getWhatsNew() {
    return allPosts.where((post) {
      final String key = _postKey(post);
      return !dismissedPostKeys.contains(key);
    }).toList();
  }

  void _dismissPost(Map<String, dynamic> post) {
    final String key = _postKey(post);
    if (mounted) {
      setState(() {
        dismissedPostKeys.add(key);
      });
    }
  }

  void switchTab(int index) {
    if (mounted) {
      setState(() {
        currentTab = index;
      });
    }
  }

  String _postKey(Map<String, dynamic> post) {
    final dynamic id =
        post['postID'] ?? post['postId'] ?? post['PostId'] ?? post['Id'];
    if (id != null && id.toString().isNotEmpty) {
      return 'id:${id.toString()}';
    }
    final dynamic userId =
        post['userID'] ?? post['userId'] ?? post['UserId'] ?? '';
    final dynamic ts =
        post['createdAt'] ?? post['timestamp'] ?? post['date'] ?? '';
    final dynamic title = post['title'] ?? '';
    return 'fallback:${userId.toString()}|${ts.toString()}|${title.toString()}';
  }

  int? _extractPostIdFromMap(Map<String, dynamic> map) {
    final candidates = [
      'postId',
      'postID',
      'PostId',
      'PostID',
      'id',
      'Id',
      'post_id',
    ];
    for (final key in candidates) {
      if (map.containsKey(key)) {
        final raw = map[key];
        if (raw is int) return raw;
        final parsed = int.tryParse(raw?.toString() ?? '');
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  int _getListItemCount() {
    final recentActivity = getRecentActivity();
    final whatsNew = getWhatsNew();

    int count = recentActivity.length;
    if (recentActivity.isEmpty) count += 1; // Empty message
    count += 2; // Spacer + "What's New" header
    count += whatsNew.length;

    return count;
  }

  Widget _buildListItem(BuildContext context, int index) {
    final recentActivity = getRecentActivity();
    final whatsNew = getWhatsNew();

    // Recent Activity items
    if (index < recentActivity.length) {
      return _buildPostCard(context, recentActivity[index], false);
    }
    index -= recentActivity.length;

    // Empty message for Recent Activity
    if (recentActivity.isEmpty && index == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppConstants.spacingLarge,
            horizontal: AppConstants.paddingMedium,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.trending_up,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No Recent Activity',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'Posts you create or interact with will appear here.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    if (recentActivity.isEmpty) index -= 1;

    // Spacer
    if (index == 0) {
      return const SizedBox(height: AppConstants.spacingLarge);
    }
    index -= 1;

    // "What's New" header
    if (index == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppConstants.spacingMedium,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.primary.withOpacity(0.8),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.paddingMedium,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.auto_awesome,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "What's New",
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    index -= 1;

    // What's New items
    if (index < whatsNew.length) {
      return _buildPostCard(context, whatsNew[index], true);
    }

    return const SizedBox.shrink();
  }

  Widget _buildPostCard(
    BuildContext context,
    Map<String, dynamic> post,
    bool isDismissible,
  ) {
    final String title = (post['title'] ?? 'No Title').toString();
    final String description =
        (post['description'] ?? 'No Description').toString();
    final String posterName =
        (post['userName'] ?? post['UserName'] ?? '').toString();
    final String? photoUrl = (post['userPhotoUrl'])?.toString();
    final String? attachmentURL = (post['attachmentURL'])?.toString();
    final hasAttachment = attachmentURL != null && attachmentURL.isNotEmpty;

    // Debug: Print attachment URL to console
    if (hasAttachment) {
      print('DEBUG ATTACHMENT URL: $attachmentURL');
    }

    final card = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PostDetailPage(post: post),
                  ),
                );
              },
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
                padding: const EdgeInsets.all(AppConstants.paddingMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header with avatar and user info
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.white.withOpacity(0.3),
                        backgroundImage:
                            (photoUrl != null && photoUrl.isNotEmpty)
                                ? NetworkImage(photoUrl)
                                : null,
                        child:
                            (photoUrl == null || photoUrl.isEmpty)
                                ? Text(
                                  posterName.isNotEmpty
                                      ? posterName[0].toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                )
                                : null,
                      ),
                      const SizedBox(width: AppConstants.spacingMedium),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              posterName.isNotEmpty ? posterName : 'User',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                            ),
                            Text(
                              'Just now',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: Colors.white.withOpacity(0.7)),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.more_vert,
                        color: Colors.white.withOpacity(0.7),
                        size: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.spacingMedium),
                  // Title
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: Colors.white,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  // Description
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withOpacity(0.85),
                      height: 1.4,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (hasAttachment) ...[
                    const SizedBox(height: 12),
                    _buildAttachmentIndicator(attachmentURL),
                  ],
                  const SizedBox(height: AppConstants.spacingMedium),
                  // Action row
                  Row(
                    children: [
                      _buildActionButton(Icons.favorite_border, 'Like'),
                      const SizedBox(width: 12),
                      _buildActionButton(Icons.comment_outlined, 'Comment'),
                      const SizedBox(width: 12),
                      _buildActionButton(Icons.share_outlined, 'Share'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );

    if (!isDismissible) return card;

    return Dismissible(
      key: ValueKey<String>(_postKey(post)),
      direction: DismissDirection.endToStart,
      onDismissed: (direction) {
        _dismissPost(post);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"$title" removed from feed'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.red.shade600,
            action: SnackBarAction(
              label: 'Undo',
              textColor: Colors.white,
              onPressed: () {
                if (mounted) {
                  setState(() {
                    dismissedPostKeys.remove(_postKey(post));
                  });
                }
              },
            ),
          ),
        );
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppConstants.paddingMedium),
        decoration: BoxDecoration(
          color: Colors.red.shade500,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: card,
    );
  }

  Widget _buildActionButton(IconData icon, String label) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: Colors.white.withOpacity(0.8)),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentIndicator(String attachmentURL) {
    final fileName = attachmentURL.split('/').last;
    final extension = fileName.split('.').last.toLowerCase();

    IconData icon = Icons.attach_file;
    switch (extension) {
      case 'pdf':
        icon = Icons.picture_as_pdf;
        break;
      case 'doc':
      case 'docx':
        icon = Icons.description;
        break;
      case 'cs':
      case 'java':
      case 'cpp':
      case 'py':
      case 'js':
      case 'ts':
      case 'dart':
        icon = Icons.code;
        break;
      case 'xls':
      case 'xlsx':
        icon = Icons.table_chart;
        break;
      case 'ppt':
      case 'pptx':
        icon = Icons.slideshow;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        border: Border.all(color: Colors.white.withOpacity(0.3), width: 1.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              fileName,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white,
                overflow: TextOverflow.ellipsis,
              ),
              maxLines: 1,
            ),
          ),
          Icon(Icons.open_in_new, color: Colors.white.withOpacity(0.8), size: 14),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return WillPopScope(
      onWillPop: () async => false,
      child: Scaffold(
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
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 360),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) {
                final offsetAnimation = Tween<Offset>(
                  begin: const Offset(0.08, 0),
                  end: Offset.zero,
                ).chain(CurveTween(curve: Curves.easeOut)).animate(animation);
                return SlideTransition(
                  position: offsetAnimation,
                  child: FadeTransition(opacity: animation, child: child),
                );
              },
              child:
                  currentTab == 2
                      ? const StudyGroupContent(key: ValueKey<int>(2))
                      : currentTab == 1
                      ? const PeopleScreen(key: ValueKey<int>(1))
                      : _buildHomeGrid(context),
            ),
          ),
        ),
        floatingActionButton:
            (currentTab == 2 || currentTab == 0)
                ? ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.2),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                child: FloatingActionButton(
                  onPressed: () {
                    if (currentTab == 2) {
                      // Study Group create/join dialog (unchanged)
                      showDialog(
                        context: context,
                        builder: (context) {
                          final nameController = TextEditingController();
                          final codeController = TextEditingController();
                          return AlertDialog(
                            title: const Text('Create'),
                            content: SizedBox(
                              width: double.maxFinite,
                              child: DefaultTabController(
                                length: 2,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const TabBar(
                                      tabs: [
                                        Tab(text: 'Create'),
                                        Tab(text: 'Join'),
                                      ],
                                    ),
                                    SizedBox(
                                      height: 200,
                                      child: TabBarView(
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.all(8.0),
                                            child: Column(
                                              children: [
                                                TextField(
                                                  controller: nameController,
                                                  decoration:
                                                      const InputDecoration(
                                                        labelText: 'Group Name',
                                                      ),
                                                ),
                                                const SizedBox(height: 12),
                                                ElevatedButton(
                                                  onPressed: () {
                                                    Navigator.pop(context);
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Created group: ${nameController.text}',
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  child: const Text(
                                                    'Create Study Group',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.all(8.0),
                                            child: Column(
                                              children: [
                                                TextField(
                                                  controller: codeController,
                                                  decoration: const InputDecoration(
                                                    labelText:
                                                        'Invite Code or Group ID',
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                ElevatedButton(
                                                  onPressed: () {
                                                    Navigator.pop(context);
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Requested to join: ${codeController.text}',
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  child: const Text(
                                                    'Join Study Group',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    } else {
                      // Home: open real search screen
                      showDialog(
                        context: context,
                        builder:
                            (context) => AlertDialog(
                              title: const Text('Create'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    title: const Text('Create Connection'),
                                    onTap: () {
                                      Navigator.pop(context);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (context) =>
                                                  const SearchUsersScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                  ListTile(
                                    title: const Text('Create Post'),
                                    onTap: () {
                                      Navigator.pop(context);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (context) => const PostPage(),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                      );
                    }
                  },
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  child: const Icon(Icons.add, color: Colors.white),
                ),
                    ),
                  ),            )
                : null,
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(20),
        bottomRight: Radius.circular(20),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            border: Border(
              bottom: BorderSide(color: Colors.white.withOpacity(0.3), width: 1.5),
            ),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.paddingMedium,
            vertical: 12,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // New Request Button - Enhanced (Hidden - feature scrapped)
              Visibility(
                visible: false,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.4),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ServiceRequestScreen(),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_circle_outline,
                                  size: 18,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'New Request',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          // Profile Menu - Enhanced
          PopupMenuButton(
            onSelected: (value) {
              if (value == 'logout') {
                Session.clear();
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const SignInScreen()),
                );
              } else if (value == 'profile') {
                final int? uid = Session.userID;
                final String? uname = Session.userName;
                if (uid != null && uname != null && uname.isNotEmpty) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) =>
                              AccountScreen(userID: uid, userName: uname),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please sign in to view your profile.'),
                    ),
                  );
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SignInScreen(),
                    ),
                  );
                }
              } else if (value == 'settings') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SettingsScreen(),
                  ),
                ).then((_) {
                  setState(() {});
                });
              }
            },
            position: PopupMenuPosition.under,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            itemBuilder:
                (context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'profile',
                    child: Row(
                      children: [
                        Icon(Icons.person_outline, size: 20),
                        SizedBox(width: 12),
                        Text('Profile'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'settings',
                    child: Row(
                      children: [
                        Icon(Icons.settings_outlined, size: 20),
                        SizedBox(width: 12),
                        Text('Settings'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem<String>(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(Icons.logout, size: 20, color: Colors.red),
                        SizedBox(width: 12),
                        Text('Logout', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
            child: FutureBuilder<Map<String, dynamic>>(
              future: _getCurrentUserProfile(),
              builder: (context, snapshot) {
                String? photoUrl;
                if (snapshot.hasData) {
                  photoUrl =
                      (snapshot.data?['profilePictureURL'] ??
                              snapshot.data?['profilePictureUrl'] ??
                              snapshot.data?['ProfilePictureURL'])
                          ?.toString();
                }

                return Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.primary.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: colorScheme.primaryContainer,
                    backgroundImage:
                        (photoUrl != null && photoUrl.isNotEmpty)
                            ? NetworkImage(photoUrl)
                            : null,
                    child:
                        (photoUrl == null || photoUrl.isEmpty)
                            ? Icon(
                              Icons.person,
                              size: 22,
                              color: colorScheme.primary,
                            )
                            : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
              ),
            ),
                    );
  }

  Future<Map<String, dynamic>> _getCurrentUserProfile() async {
    try {
      final int? uid = Session.userID;
      if (uid == null) return {};
      final api = APIAuth();
      return await api.getProfile(uid);
    } catch (e) {
      print('Error fetching current user profile: $e');
      return {};
    }
  }

  Widget buildActivityCard(
    BuildContext context,
    String name,
    String message,
    IconData icon,
    VoidCallback onTap,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Card(
          color: Colors.white.withOpacity(0.15),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: Colors.white.withOpacity(0.3),
              width: 1.5,
            ),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.white.withOpacity(0.3),
              child: Icon(icon, color: Colors.white),
            ),
            title: Text(
              name,
              style: textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              message,
              style: textTheme.bodySmall?.copyWith(
                color: Colors.white.withOpacity(0.85),
              ),
            ),
            trailing: Icon(
              Icons.chevron_right,
              color: Colors.white.withOpacity(0.7),
            ),
            onTap: onTap,
          ),
        ),
      ),
    );
  }

  Widget _buildHomeGrid(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      key: const ValueKey<int>(0),
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.paddingMedium,
        vertical: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.paddingSmall,
            ),
            child: Text(
              'Welcome',
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.paddingSmall,
            ),
            child: Text(
              'Quick access to requests, discussions, groups and people.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white.withOpacity(0.85),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.paddingMedium,
                vertical: 6,
              ),
              children: [
                // Service Requests tile - Hidden (feature scrapped)
                Visibility(
                  visible: false,
                  child: _buildListTile(
                    context,
                    Icons.build_circle_outlined,
                    'Service Requests',
                    'Browse and create service requests',
                    Colors.blue.shade400,
                    Colors.blue.shade700,
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (context) => const ServiceRequestsListScreen(),
                        ),
                      );
                    },
                  ),
                ),
                _buildListTile(
                  context,
                  Icons.forum_outlined,
                  'Discussions',
                  'Join conversations and share ideas',
                  Colors.indigo.shade400,
                  Colors.indigo.shade700,
                  () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DiscussionsScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                _buildListTile(
                  context,
                  Icons.group_outlined,
                  'Groups',
                  'Connect with study groups',
                  Colors.blue.shade500,
                  Colors.blue.shade800,
                  () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const StudyGroupScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                _buildListTile(
                  context,
                  Icons.people_outline,
                  'People',
                  'Discover and connect with others',
                  Colors.indigo.shade500,
                  Colors.indigo.shade800,
                  () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PeopleScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(
    BuildContext context,
    IconData icon,
    String label,
    Color colorStart,
    Color colorEnd,
    VoidCallback onTap,
  ) {
    final theme = Theme.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withOpacity(0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 46, color: Colors.white),
                  const SizedBox(height: 12),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListTile(
    BuildContext context,
    IconData icon,
    String title,
    String description,
    Color colorStart,
    Color colorEnd,
    VoidCallback onTap,
  ) {
    final theme = Theme.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withOpacity(0.25),
                    Colors.white.withOpacity(0.15),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withOpacity(0.35),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 32,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white.withOpacity(0.7),
                    size: 18,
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
