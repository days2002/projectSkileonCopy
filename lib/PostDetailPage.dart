import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'API_Auth.dart';
import 'app_constants.dart';
import 'session.dart';
import 'models/comment.dart';

class PostDetailPage extends StatefulWidget {
  final Map<String, dynamic> post;

  const PostDetailPage({super.key, required this.post});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  late Future<String> _userNameFuture;
  final TextEditingController _commentController = TextEditingController();
  List<Comment> _comments = [];
  bool _loadingComments = false;
  Timer? _ticker;
  int _lastCommentId = 0;
  bool _showCommentInput = false;

  int? _getPostIdFromMap(Map<String, dynamic> map) {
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

  int? _getSkillIdFromMap(Map<String, dynamic> map) {
    final candidates = ['SkillId', 'skillId', 'skillID', 'skill_id'];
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

  String? _getSkillName(int? skillId) {
    if (skillId == null) return null;
    for (final s in AppConstants.skills) {
      if (s.id == skillId) return s.name;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _userNameFuture = _fetchUserName();
    _loadComments();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      _checkForNewComments();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _commentController.dispose();
    super.dispose();
  }

  Future<String> _fetchUserName() async {
    try {
      final dynamic rawId =
          widget.post['userID'] ??
          widget.post['userId'] ??
          widget.post['UserId'] ??
          widget.post['Id'];
      final int? userId =
          rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');

      if (userId == null) return 'Unknown';

      final api = APIAuth();
      return await api.getUserName(userId);
    } catch (e) {
      return 'Unknown';
    }
  }

  Future<void> _loadComments() async {
    setState(() {
      _loadingComments = true;
    });
    try {
      final api = APIAuth();
      final int? postId = _getPostIdFromMap(widget.post);
      if (postId == null) {
        // Ensure comments are cleared in state when post id is missing
        setState(() {
          _comments = [];
          _lastCommentId = 0;
        });
        return;
      }
      final List<Map<String, dynamic>> data = await api.getComments(postId);
      setState(() {
        _comments = data.map((m) => Comment.fromMap(m)).toList();
        // track latest comment id
        if (_comments.isNotEmpty) {
          _lastCommentId = _comments
              .map((c) => c.commentId)
              .reduce((a, b) => a > b ? a : b);
        } else {
          _lastCommentId = 0;
        }
      });
    } catch (e) {
      // ignore errors for now
    } finally {
      setState(() {
        _loadingComments = false;
      });
    }
  }

  Future<void> _checkForNewComments() async {
    try {
      final int? postId = _getPostIdFromMap(widget.post);
      if (postId == null) return;
      final api = APIAuth();
      final List<Map<String, dynamic>> data = await api.getComments(postId);
      final fetched = data.map((m) => Comment.fromMap(m)).toList();
      if (fetched.isEmpty) return;
      final newest = fetched
          .map((c) => c.commentId)
          .reduce((a, b) => a > b ? a : b);
      if (newest > _lastCommentId) {
        // update list and notify user
        setState(() {
          _comments = fetched;
          _lastCommentId = newest;
        });
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('New comments')));
        }
      }
    } catch (e) {
      // ignore polling errors
    }
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    final int? uid = Session.userID;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to comment')),
      );
      return;
    }
    final int? postId = _getPostIdFromMap(widget.post);
    if (postId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to determine post id for comment'),
        ),
      );
      return;
    }

    try {
      final api = APIAuth();
      await api.createComment(postId, uid, text);
      _commentController.clear();
      setState(() {
        _showCommentInput = false;
      });
      await _loadComments();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to post comment: $e')));
    }
  }

  void _clearComment() {
    setState(() {
      _commentController.clear();
      _showCommentInput = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dynamic rawId =
        widget.post['userID'] ??
        widget.post['userId'] ??
        widget.post['UserId'] ??
        widget.post['Id'];
    final int? userId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    final int? skillId = _getSkillIdFromMap(widget.post);
    final String? skillName = _getSkillName(skillId);

    return Scaffold(
      appBar: AppBar(title: const Text('Post Details')),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 80.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.post['title'] ?? 'No Title',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                if (skillName != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.withOpacity(0.2)),
                    ),
                    child: Text(
                      skillName,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.blueGrey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                FutureBuilder<String>(
                  future: _userNameFuture,
                  builder: (context, snapshot) {
                    final userName = snapshot.data ?? 'Unknown';
                    final userIdText = userId != null ? ' (ID: $userId)' : '';
                    return Text(
                      'Posted by $userName$userIdText',
                      style: const TextStyle(fontSize: 16, color: Colors.grey),
                    );
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  widget.post['description'] ?? 'No Description',
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(height: 16),
                if (widget.post['attachmentURL'] != null &&
                    widget.post['attachmentURL'].toString().isNotEmpty)
                  _buildAttachmentPreview(
                    widget.post['attachmentURL'].toString(),
                  ),
                const SizedBox(height: 24),
                const Text(
                  'Comments',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (_loadingComments)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_comments.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48.0),
                      child: Column(
                        children: [
                          Icon(
                            Icons.comment_outlined,
                            size: 64,
                            color: Colors.grey.shade300,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'It\'s empty in here...',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Be the first to share your thoughts!',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade500,
                            ),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                _showCommentInput = true;
                              });
                            },
                            icon: const Icon(Icons.edit),
                            label: const Text('Write a comment'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _comments.length,
                    itemBuilder: (context, index) {
                      final c = _comments[index];
                      return _buildCommentTile(c);
                    },
                  ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildCommentInputSection(),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentInputSection() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16.0),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        child:
            _showCommentInput
                ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _commentController,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Write a comment...',
                      ),
                      maxLines: 3,
                      autofocus: true,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _clearComment,
                            child: const Text('Clear'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _submitComment,
                            child: const Text('Post'),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
                : SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _showCommentInput = true;
                      });
                    },
                    icon: const Icon(Icons.comment),
                    label: const Text('Respond'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
      ),
    );
  }

  Widget _buildCommentTile(Comment comment) {
    return FutureBuilder<String>(
      future: _fetchCommentUserName(comment.userID),
      builder: (context, snapshot) {
        final userName = snapshot.data ?? 'User ${comment.userID}';
        return ListTile(
          leading: CircleAvatar(
            child: Text(
              userName.isNotEmpty ? userName[0].toUpperCase() : '?',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          title: Text(userName),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                comment.commentText,
                style: const TextStyle(color: Colors.black87),
              ),
              const SizedBox(height: 4),
              Text(
                comment.createdAt?.toLocal().toString() ?? '',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAttachmentPreview(String attachmentURL) {
    final extension = _getFileExtension(attachmentURL);
    final icon = _getFileIcon(extension);
    final fileName = attachmentURL.split('/').last;
    final type = _getAttachmentType(extension);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.blue, width: 2),
            borderRadius: BorderRadius.circular(8),
            color: Colors.blue.withOpacity(0.05),
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.blue, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        overflow: TextOverflow.ellipsis,
                      ),
                      maxLines: 1,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getAttachmentSubtitle(type),
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.open_in_new, color: Colors.blue),
                onPressed: () => _openAttachment(attachmentURL),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildInlineAttachment(attachmentURL, fileName, type),
      ],
    );
  }

  Future<String> _fetchCommentUserName(int userId) async {
    try {
      final api = APIAuth();
      return await api.getUserName(userId);
    } catch (e) {
      return 'User $userId';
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
        final cleaned = fromQuery.toLowerCase().split('/').last;
        return cleaned;
      }
    } catch (e) {
      // ignore and fallthrough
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

  _AttachmentType _getAttachmentType(String extension) {
    switch (extension) {
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'bmp':
      case 'webp':
        return _AttachmentType.image;
      case 'mp4':
      case 'mov':
      case 'm4v':
      case 'webm':
      case 'mkv':
      case 'avi':
        return _AttachmentType.video;
      case 'mp3':
      case 'wav':
      case 'm4a':
      case 'aac':
      case 'flac':
        return _AttachmentType.audio;
      case 'pdf':
        return _AttachmentType.pdf;
      case 'doc':
      case 'docx':
      case 'xls':
      case 'xlsx':
      case 'ppt':
      case 'pptx':
      case 'txt':
      case 'md':
        return _AttachmentType.document;
      default:
        return _AttachmentType.other;
    }
  }

  String _getAttachmentSubtitle(_AttachmentType type) {
    switch (type) {
      case _AttachmentType.image:
        return 'Image preview';
      case _AttachmentType.video:
        return 'Video preview';
      case _AttachmentType.audio:
        return 'Audio preview';
      case _AttachmentType.pdf:
        return 'PDF preview';
      case _AttachmentType.document:
        return 'Document';
      case _AttachmentType.other:
        return 'Attachment';
    }
  }

  Widget _buildInlineAttachment(
    String url,
    String fileName,
    _AttachmentType type,
  ) {
    switch (type) {
      case _AttachmentType.image:
        return _buildPreviewWrapper(
          url,
          type,
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              url,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return SizedBox(
                  height: 200,
                  child: Center(
                    child: CircularProgressIndicator(
                      value:
                          loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                return _buildUnsupportedAttachment(
                  fileName,
                  'Unable to load image preview.',
                );
              },
            ),
          ),
        );
      case _AttachmentType.video:
        return _buildPreviewWrapper(
          url,
          type,
          _VideoAttachmentPlayer(url: url),
        );
      case _AttachmentType.audio:
        return _buildPreviewWrapper(
          url,
          type,
          _AudioAttachmentPlayer(url: url, title: fileName),
        );
      case _AttachmentType.pdf:
        return _buildPreviewWrapper(
          url,
          type,
          SizedBox(
            height: 220,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SfPdfViewer.network(url),
            ),
          ),
        );
      case _AttachmentType.document:
        return _buildUnsupportedAttachment(
          fileName,
          'Document preview not available. Tap the open button to view.',
        );
      case _AttachmentType.other:
        return _buildUnsupportedAttachment(
          fileName,
          'Preview not available. Tap the open button to view.',
        );
    }
  }

  Widget _buildPreviewWrapper(String url, _AttachmentType type, Widget child) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _openAttachmentPreview(url, type),
      child: Stack(
        alignment: Alignment.center,
        children: [
          child,
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Tap to open',
                style: TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openAttachmentPreview(String url, _AttachmentType type) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _AttachmentFullScreenPage(url: url, type: type),
        fullscreenDialog: true,
      ),
    );
  }

  Widget _buildUnsupportedAttachment(String fileName, String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
        color: Colors.grey.shade50,
      ),
      child: Row(
        children: [
          const Icon(Icons.insert_drive_file, color: Colors.grey),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    overflow: TextOverflow.ellipsis,
                  ),
                  maxLines: 1,
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAttachment(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open attachment')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error opening attachment: $e')));
      }
    }
  }
}

enum _AttachmentType { image, video, audio, pdf, document, other }

class _AudioAttachmentPlayer extends StatefulWidget {
  final String url;
  final String title;

  const _AudioAttachmentPlayer({required this.url, required this.title});

  @override
  State<_AudioAttachmentPlayer> createState() => _AudioAttachmentPlayerState();
}

class _AudioAttachmentPlayerState extends State<_AudioAttachmentPlayer> {
  late final AudioPlayer _player;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  PlayerState _playerState = PlayerState.stopped;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _player.onDurationChanged.listen((duration) {
      if (!mounted) return;
      setState(() => _duration = duration);
    });
    _player.onPositionChanged.listen((position) {
      if (!mounted) return;
      setState(() => _position = position);
    });
    _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _playerState = state);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_playerState == PlayerState.playing) {
      await _player.pause();
      return;
    }
    await _player.play(UrlSource(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _playerState == PlayerState.playing;
    final totalMs = _duration.inMilliseconds.toDouble();
    final positionMs =
        totalMs == 0
            ? 0.0
            : _position.inMilliseconds.toDouble().clamp(0, totalMs).toDouble();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: _togglePlay,
                icon: Icon(isPlaying ? Icons.pause_circle : Icons.play_circle),
                iconSize: 36,
                color: Colors.blue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          Slider(
            value: totalMs == 0 ? 0 : positionMs,
            min: 0,
            max: totalMs == 0 ? 1 : totalMs,
            onChanged:
                totalMs == 0
                    ? null
                    : (value) {
                      _player.seek(Duration(milliseconds: value.toInt()));
                    },
          ),
          Text(
            '${_formatDuration(_position)} / ${_formatDuration(_duration)}',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '${duration.inHours > 0 ? '${twoDigits(duration.inHours)}:' : ''}$minutes:$seconds';
  }
}

class _VideoAttachmentPlayer extends StatefulWidget {
  final String url;

  const _VideoAttachmentPlayer({required this.url});

  @override
  State<_VideoAttachmentPlayer> createState() => _VideoAttachmentPlayerState();
}

class _VideoAttachmentPlayerState extends State<_VideoAttachmentPlayer> {
  late final VideoPlayerController _controller;
  late final Future<void> _initializeFuture;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initializeFuture = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    if (_controller.value.isPlaying) {
      await _controller.pause();
    } else {
      await _controller.play();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initializeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 220,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (_controller.value.hasError) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text('Unable to load video preview.'),
          );
        }

        return Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(_controller),
                    if (!_controller.value.isPlaying)
                      Container(
                        color: Colors.black45,
                        child: const Icon(
                          Icons.play_arrow,
                          color: Colors.white,
                          size: 64,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                IconButton(
                  onPressed: _togglePlayback,
                  icon: Icon(
                    _controller.value.isPlaying
                        ? Icons.pause_circle
                        : Icons.play_circle,
                  ),
                  color: Colors.blue,
                ),
                Expanded(
                  child: VideoProgressIndicator(
                    _controller,
                    allowScrubbing: true,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _AttachmentFullScreenPage extends StatelessWidget {
  final String url;
  final _AttachmentType type;

  const _AttachmentFullScreenPage({required this.url, required this.type});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Preview'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(child: Center(child: _buildBody())),
    );
  }

  Widget _buildBody() {
    switch (type) {
      case _AttachmentType.image:
        return InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.network(url, fit: BoxFit.contain),
        );
      case _AttachmentType.pdf:
        return SfPdfViewer.network(url);
      case _AttachmentType.video:
        return Padding(
          padding: const EdgeInsets.all(12.0),
          child: _VideoAttachmentPlayer(url: url),
        );
      case _AttachmentType.audio:
        return Padding(
          padding: const EdgeInsets.all(12.0),
          child: _AudioAttachmentPlayer(url: url, title: url.split('/').last),
        );
      case _AttachmentType.document:
      case _AttachmentType.other:
        return const Text('Preview not available.');
    }
  }
}
