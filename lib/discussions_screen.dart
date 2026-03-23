import 'package:flutter/material.dart';
import 'API_Auth.dart';
import 'PostDetailPage.dart';
import 'PostPage.dart';
import 'app_constants.dart';

class DiscussionsScreen extends StatefulWidget {
  const DiscussionsScreen({super.key});

  @override
  State<DiscussionsScreen> createState() => _DiscussionsScreenState();
}

class _DiscussionsScreenState extends State<DiscussionsScreen> {
  List<Map<String, dynamic>> allPosts = [];
  bool isLoading = false;
  int? selectedSkillId;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    setState(() {
      isLoading = true;
    });

    try {
      final api = APIAuth();
      final fetched = await api.getPosts();

      // Resolve user names; best-effort.
      final Set<int> userIds = {};
      for (final p in fetched) {
        final raw = p['userID'] ?? p['userId'] ?? p['UserId'];
        final int? uid = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
        if (uid != null) userIds.add(uid);
      }

      final nameById = <int, String>{};
      final photoById = <int, String>{};

      await Future.wait(
        userIds.map((uid) async {
          try {
            final name = await api.getUserName(uid);
            nameById[uid] = name;
            final profile = await api.getProfile(uid);
            final photo =
                (profile['profilePictureURL'] ??
                        profile['photoUrl'] ??
                        profile['photoURL'])
                    ?.toString() ??
                '';
            if (photo.isNotEmpty) photoById[uid] = photo;
          } catch (e) {
            nameById[uid] = 'Unknown';
          }
        }),
      );

      setState(() {
        final mapped =
            fetched.map<Map<String, dynamic>>((p) {
              final raw = p['userID'] ?? p['userId'] ?? p['UserId'];
              final int? uid =
                  raw is int ? raw : int.tryParse(raw?.toString() ?? '');
              final int? pid = _extractPostId(p);
              if (pid == null) {
                print(
                  'Warning: discussions fetched post missing id keys: ${p.keys.toList()}',
                );
              }
              return {
                ...p,
                'userName': uid != null ? (nameById[uid] ?? 'User') : 'User',
                if (uid != null && photoById[uid] != null)
                  'userPhotoUrl': photoById[uid],
                if (pid != null) 'postId': pid,
              };
            }).toList();

        mapped.sort(_comparePostsByLatest);
        allPosts = mapped;
      });
    } catch (e) {
      print('Error loading posts: $e');
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Widget _buildPostCard(Map<String, dynamic> post) {
    final title = (post['title'] ?? 'No Title').toString();
    final desc = (post['description'] ?? '').toString();
    final poster = (post['userName'] ?? 'User').toString();
    final photo = (post['userPhotoUrl'])?.toString() ?? '';
    final attachmentUrl = (post['attachmentURL'])?.toString() ?? '';
    final hasAttachment = attachmentUrl.isNotEmpty;
    final int? skillId = _extractSkillId(post);
    final String? skillName = _getSkillName(skillId);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (c) => PostDetailPage(post: post)),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(AppConstants.paddingMedium),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundImage:
                          photo.isNotEmpty
                              ? NetworkImage(photo) as ImageProvider
                              : null,
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer,
                      child:
                          photo.isEmpty
                              ? Text(
                                poster.isNotEmpty
                                    ? poster[0].toUpperCase()
                                    : '?',
                              )
                              : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            poster,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (_extractPostDate(post) != null)
                            Text(
                              _formatTimestamp(_extractPostDate(post)),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: Colors.grey),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (skillName != null) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.withOpacity(0.2)),
                      ),
                      child: Text(
                        skillName,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.blueGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  desc,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (hasAttachment) ...[
                  const SizedBox(height: 10),
                  _buildAttachmentPreviewChip(attachmentUrl),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentPreviewChip(String url) {
    final fileName = _getFileName(url);
    final extension = _getFileExtension(url);
    final icon = _getFileIcon(extension);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.blue.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.blueGrey),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.attach_file, size: 14, color: Colors.blueGrey),
        ],
      ),
    );
  }

  String _getFileName(String url) {
    try {
      final uri = Uri.tryParse(url);
      final path = uri?.path ?? url;
      return path.split('/').last;
    } catch (e) {
      return 'attachment';
    }
  }

  String _getFileExtension(String url) {
    try {
      final uri = Uri.tryParse(url);
      final path = uri?.path ?? url;
      final lastSegment = path.split('/').last;
      if (lastSegment.contains('.')) {
        final ext = lastSegment.split('.').last.toLowerCase();
        if (ext.isNotEmpty) return ext;
      }
      final query = uri?.queryParameters ?? const {};
      final fromQuery =
          query['format'] ??
          query['ext'] ??
          query['extension'] ??
          query['type'];
      if (fromQuery != null && fromQuery.isNotEmpty) {
        return fromQuery.toLowerCase().split('/').last;
      }
    } catch (e) {
      // ignore
    }
    return 'file';
  }

  IconData _getFileIcon(String extension) {
    switch (extension) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow;
      case 'cs':
      case 'java':
      case 'cpp':
      case 'c':
      case 'h':
      case 'py':
      case 'js':
      case 'ts':
      case 'dart':
        return Icons.code;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'bmp':
      case 'webp':
        return Icons.image;
      case 'mp4':
      case 'mov':
      case 'm4v':
      case 'webm':
      case 'mkv':
      case 'avi':
        return Icons.video_library;
      case 'mp3':
      case 'wav':
      case 'm4a':
      case 'aac':
      case 'flac':
        return Icons.music_note;
      default:
        return Icons.attach_file;
    }
  }

  @override
  Widget build(BuildContext context) {
    final visiblePosts = _visiblePosts;

    return Scaffold(
      appBar: AppBar(title: const Text('Discussions')),
      body: RefreshIndicator(
        onRefresh: _loadPosts,
        child:
            isLoading
                ? const Center(child: CircularProgressIndicator())
                : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _buildSkillFilterBar()),
                    if (visiblePosts.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 120),
                          child: Center(
                            child: Text(
                              selectedSkillId == null
                                  ? 'No posts yet'
                                  : 'No posts for this skill',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.all(
                          AppConstants.paddingMedium,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              if (index.isOdd) {
                                return const SizedBox(
                                  height: AppConstants.spacingMedium,
                                );
                              }
                              final itemIndex = index ~/ 2;
                              return _buildPostCard(visiblePosts[itemIndex]);
                            },
                            childCount:
                                visiblePosts.isEmpty
                                    ? 0
                                    : visiblePosts.length * 2 - 1,
                          ),
                        ),
                      ),
                  ],
                ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          // Open create post page and refresh after returning
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (c) => const PostPage()),
          );
          _loadPosts();
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSkillFilterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.paddingMedium,
        AppConstants.paddingMedium,
        AppConstants.paddingMedium,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Filter by skill',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: selectedSkillId == null,
                  onSelected: (_) {
                    setState(() {
                      selectedSkillId = null;
                    });
                  },
                ),
                const SizedBox(width: 8),
                ...AppConstants.skills.map(
                  (skill) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(skill.name),
                      selected: selectedSkillId == skill.id,
                      onSelected: (_) {
                        setState(() {
                          selectedSkillId =
                              selectedSkillId == skill.id ? null : skill.id;
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> get _visiblePosts {
    if (selectedSkillId == null) return allPosts;
    return allPosts
        .where((p) => _extractSkillId(p) == selectedSkillId)
        .toList();
  }

  int? _extractPostId(Map<String, dynamic> map) {
    final candidates = ['postId', 'postID', 'PostId', 'id', 'Id', 'post_id'];
    for (final k in candidates) {
      if (map.containsKey(k)) {
        final raw = map[k];
        if (raw is int) return raw;
        final parsed = int.tryParse(raw?.toString() ?? '');
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  int? _extractSkillId(Map<String, dynamic> map) {
    final candidates = ['SkillId', 'skillId', 'skillID', 'skill_id'];
    for (final k in candidates) {
      if (map.containsKey(k)) {
        final raw = map[k];
        if (raw is int) return raw;
        final parsed = int.tryParse(raw?.toString() ?? '');
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  String? _getSkillName(int? skillId) {
    if (skillId == null) return null;
    for (final s in AppConstants.skills) {
      if (s.id == skillId) return s.name;
    }
    return null;
  }

  DateTime? _extractPostDate(Map<String, dynamic> map) {
    final candidates = ['createdAt', 'CreatedAt', 'timestamp', 'date'];
    for (final k in candidates) {
      if (map.containsKey(k)) {
        final raw = map[k];
        if (raw is DateTime) return raw;
        final parsed = DateTime.tryParse(raw?.toString() ?? '');
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  int _comparePostsByLatest(Map<String, dynamic> a, Map<String, dynamic> b) {
    final da = _extractPostDate(a);
    final db = _extractPostDate(b);
    if (da != null && db != null) return db.compareTo(da);
    if (da != null) return -1;
    if (db != null) return 1;

    final aid = _extractPostId(a) ?? 0;
    final bid = _extractPostId(b) ?? 0;
    return bid.compareTo(aid);
  }

  String _formatTimestamp(DateTime? date) {
    if (date == null) return 'Unknown date';

    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      final mins = difference.inMinutes;
      return '$mins ${mins == 1 ? 'minute' : 'minutes'} ago';
    } else if (difference.inHours < 24) {
      final hrs = difference.inHours;
      return '$hrs ${hrs == 1 ? 'hour' : 'hours'} ago';
    } else if (difference.inDays < 7) {
      final days = difference.inDays;
      return '$days ${days == 1 ? 'day' : 'days'} ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return '$months ${months == 1 ? 'month' : 'months'} ago';
    } else {
      final years = (difference.inDays / 365).floor();
      return '$years ${years == 1 ? 'year' : 'years'} ago';
    }
  }
}
