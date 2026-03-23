import 'package:flutter/material.dart';
import 'app_constants.dart';
import 'study_group_service.dart';
import 'models/study_group.dart';
import 'session.dart';
import 'messageScreen.dart';

class StudyGroupScreen extends StatelessWidget {
  const StudyGroupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Groups'),
        centerTitle: false,
        automaticallyImplyLeading: Navigator.of(context).canPop(),
      ),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: const SafeArea(child: StudyGroupContent()),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final created = await _showCreateJoinDialog(context);
          if (created == true && context.mounted) {
            final state =
                context.findAncestorStateOfType<_StudyGroupContentState>();
            state?._loadGroups();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class StudyGroupContent extends StatefulWidget {
  const StudyGroupContent({super.key});

  @override
  State<StudyGroupContent> createState() => _StudyGroupContentState();
}

class _StudyGroupContentState extends State<StudyGroupContent> with RouteAware {
  List<StudyGroup> _groups = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Helper method to check if current user is a member of a group
  bool _isUserMemberOfGroup(StudyGroup group) {
    final currentUserName = (Session.userName ?? '').trim().toLowerCase();
    final currentUserID = (Session.userID?.toString() ?? '').trim();
    final currentUserEmail = (Session.userEmail ?? '').trim().toLowerCase();

    final membersList =
        group.members
            .split(',')
            .map((m) => m.trim().toLowerCase())
            .where((m) => m.isNotEmpty)
            .toList();

    return membersList.contains(currentUserName) ||
        (currentUserID.isNotEmpty && membersList.contains(currentUserID)) ||
        (currentUserEmail.isNotEmpty &&
            membersList.contains(currentUserEmail)) ||
        membersList.contains('you');
  }

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.of(context)?.isCurrent == true) {
      _loadGroups();
    }
  }

  Future<void> _loadGroups() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final service = StudyGroupService();
      final allGroups = await service.getGroups();
      final currentUserName = (Session.userName ?? '').trim().toLowerCase();
      final currentUserID = (Session.userID?.toString() ?? '').trim();
      final currentUserEmail = (Session.userEmail ?? '').trim().toLowerCase();
      final userGroups =
          allGroups.where((group) {
            final membersList =
                group.members
                    .split(',')
                    .map((m) => m.trim().toLowerCase())
                    .where((m) => m.isNotEmpty)
                    .toList();
            return membersList.contains(currentUserName) ||
                (currentUserID.isNotEmpty &&
                    membersList.contains(currentUserID)) ||
                (currentUserEmail.isNotEmpty &&
                    membersList.contains(currentUserEmail)) ||
                membersList.contains('you');
          }).toList();
      if (mounted) {
        setState(() {
          _groups = userGroups;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Screen title and subtitle (matching home page style)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.paddingMedium,
              vertical: 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Groups',
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your study groups and collaborations',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppConstants.spacingMedium),

          // Content area
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _errorMessage != null
                    ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 48,
                              color: Colors.red,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Error loading groups',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _errorMessage!,
                              style: theme.textTheme.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _loadGroups,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                    : _groups.isEmpty
                    ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppConstants.paddingMedium,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.group_outlined,
                              size: 72,
                              color: theme.colorScheme.primary.withOpacity(
                                0.95,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'No study groups yet',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Wanna join or create a study group?',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.grey.shade600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ElevatedButton(
                                  onPressed: () {
                                    _showCreateJoinDialog(
                                      context,
                                      initialIndex: 0,
                                    );
                                  },
                                  child: const Text('Create'),
                                ),
                                const SizedBox(width: 12),
                                OutlinedButton(
                                  onPressed: () {
                                    _showCreateJoinDialog(
                                      context,
                                      initialIndex: 1,
                                    );
                                  },
                                  child: const Text('Join'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                    : RefreshIndicator(
                      onRefresh: _loadGroups,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppConstants.paddingMedium,
                        ),
                        itemCount: _groups.length,
                        itemBuilder: (context, index) {
                          final group = _groups[index];
                          final memberCount =
                              group.members
                                  .split(',')
                                  .where((m) => m.isNotEmpty)
                                  .length;
                          final topicsList =
                              group.topics
                                  .split(',')
                                  .where((t) => t.isNotEmpty)
                                  .toList();

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              onTap: () async {
                                // Check if user is a member before allowing access
                                if (!_isUserMemberOfGroup(group)) {
                                  final joined = await _showInviteCodeDialog(
                                    context,
                                    group,
                                  );
                                  if (joined == true) {
                                    _loadGroups(); // Refresh to update membership
                                  }
                                  return;
                                }

                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => MessagesScreen(
                                          groupId: group.groupId,
                                          groupName: group.name,
                                          members: group.members,
                                          creatorName: group.creatorName,
                                        ),
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color:
                                                theme
                                                    .colorScheme
                                                    .primaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.groups,
                                            color:
                                                theme
                                                    .colorScheme
                                                    .onPrimaryContainer,
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                group.name,
                                                style: theme
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '$memberCount ${memberCount == 1 ? 'member' : 'members'}',
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      color:
                                                          Colors.grey.shade600,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right,
                                          color: Colors.grey.shade400,
                                        ),
                                      ],
                                    ),
                                    if (topicsList.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children:
                                            topicsList.take(3).map((topic) {
                                              return Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: theme
                                                      .colorScheme
                                                      .primaryContainer
                                                      .withOpacity(0.5),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: Text(
                                                  topic.trim(),
                                                  style: theme
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color:
                                                            theme
                                                                .colorScheme
                                                                .onPrimaryContainer,
                                                        fontSize: 11,
                                                      ),
                                                ),
                                              );
                                            }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
          ),
        ],
      ),
    );
  }
}

// Shows invite code dialog for restricted group access
Future<bool?> _showInviteCodeDialog(BuildContext context, StudyGroup group) {
  final inviteCodeController = TextEditingController();

  return showDialog<bool>(
    context: context,
    builder:
        (context) => AlertDialog(
          title: Row(
            children: [
              Icon(
                Icons.lock_outline,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 12),
              const Expanded(child: Text('Group Access Required')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You need to be a member to access "${group.name}".',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              const Text(
                'Enter the invite code to join:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: inviteCodeController,
                decoration: InputDecoration(
                  labelText: 'Invite Code',
                  hintText: 'Enter code',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.vpn_key),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 16,
                  ),
                ),
                textCapitalization: TextCapitalization.characters,
                autofocus: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final code = inviteCodeController.text.trim();
                if (code.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter an invite code'),
                    ),
                  );
                  return;
                }

                // Verify the invite code matches
                if (code.toUpperCase() != group.inviteCode.toUpperCase()) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Invalid invite code'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                // Join the group
                try {
                  final service = StudyGroupService();
                  final memberName = Session.userName ?? 'User';
                  await service.joinGroup(
                    inviteCode: code,
                    memberName: memberName,
                  );

                  if (context.mounted) {
                    Navigator.pop(context, true);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Successfully joined ${group.name}!'),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error joining group: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              child: const Text('Join Group'),
            ),
          ],
        ),
  );
}

// Shows the create/join dialog used by the FAB and empty-state buttons
Future<bool?> _showCreateJoinDialog(
  BuildContext context, {
  int initialIndex = 0,
}) {
  return showDialog<bool>(
    context: context,
    builder:
        (context) => DefaultTabController(
          initialIndex: initialIndex,
          length: 2,
          child: AlertDialog(
            title: const Text('Study Group'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const TabBar(
                    tabs: [
                      Tab(text: 'Create', icon: Icon(Icons.add)),
                      Tab(text: 'Join', icon: Icon(Icons.group_add)),
                    ],
                  ),
                  SizedBox(
                    height: 280,
                    child: TabBarView(
                      children: [
                        _CreateGroupTab(
                          onGroupCreated: () => Navigator.pop(context, true),
                        ),
                        _JoinGroupTab(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
  );
}

// Create Group Tab Widget
class _CreateGroupTab extends StatefulWidget {
  final VoidCallback? onGroupCreated;
  const _CreateGroupTab({this.onGroupCreated, Key? key}) : super(key: key);
  @override
  State<_CreateGroupTab> createState() => _CreateGroupTabState();
}

class _CreateGroupTabState extends State<_CreateGroupTab> {
  String _generateInviteCode({int length = 8}) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = DateTime.now().millisecondsSinceEpoch;
    final code =
        List.generate(
          length,
          (i) => chars[(rand + i * 31) % chars.length],
        ).join();
    return code;
  }

  final _nameController = TextEditingController();
  final _topicsController = TextEditingController();
  final _descriptionController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _topicsController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _createGroup() async {
    final name = _nameController.text.trim();
    final topics = _topicsController.text.trim();
    final description = _descriptionController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name')),
      );
      return;
    }
    if (topics.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter at least one topic')),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      final currentUserName =
          Session.userName?.isNotEmpty == true ? Session.userName! : 'User';
      final currentUserID = Session.userID?.toString() ?? '';
      // Only store the username and ID, not email and redundant 'You' marker
      // The creatorName field serves as the primary identifier
      final creatorMembers =
          <String>{
            currentUserName,
            if (currentUserID.isNotEmpty) currentUserID,
          }.toList();
      final inviteCode = _generateInviteCode();
      final service = StudyGroupService();
      final group = await service.createGroup(
        groupNames: name,
        topics: topics,
        description: description,
        members: creatorMembers,
        meetingTime: DateTime.now(),
        creatorName: currentUserName,
        inviteCode: inviteCode,
      );
      // Optionally: print('[DEBUG] Created group: ' + group.toJson().toString());

      if (!mounted) return;
      // Notify parent to refresh group list
      widget.onGroupCreated?.call();

      // Optionally, navigate to the group detail page after creation
      // Navigator.push(
      //   context,
      //   MaterialPageRoute(
      //     builder: (context) => StudyGroupDetailPage(group: group),
      //   ),
      // );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error creating group: $e')));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Group Name *',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.group),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _topicsController,
            decoration: const InputDecoration(
              labelText: 'Topics *',
              hintText: 'e.g., Math, Physics, Chemistry',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.topic),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
              hintText: 'What is this group about?',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.description),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _isLoading ? null : _createGroup,
            icon:
                _isLoading
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.add),
            label: Text(_isLoading ? 'Creating...' : 'Create Group'),
            style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
          ),
        ],
      ),
    );
  }
}

// Join Group Tab Widget
class _JoinGroupTab extends StatefulWidget {
  @override
  State<_JoinGroupTab> createState() => _JoinGroupTabState();
}

class _JoinGroupTabState extends State<_JoinGroupTab> {
  final _inviteCodeController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _inviteCodeController.dispose();
    super.dispose();
  }

  Future<void> _joinGroup() async {
    final inviteCode = _inviteCodeController.text.trim();
    final name = Session.userName ?? 'Unknown User';

    if (inviteCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an invite code')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final service = StudyGroupService();
      final group = await service.joinGroup(
        inviteCode: inviteCode,
        memberName: name,
      );

      if (!mounted) return;
      Navigator.pop(context);

      // Navigate to the group detail page
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => StudyGroupDetailPage(group: group),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error joining group: $e')));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _inviteCodeController,
            decoration: const InputDecoration(
              labelText: 'Invite Code *',
              hintText: 'Enter the group invite code',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.vpn_key),
            ),
            textCapitalization: TextCapitalization.characters,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              children: [
                Icon(Icons.person, color: Colors.grey.shade600),
                const SizedBox(width: 12),
                Text(
                  'Joining as: ${Session.userName ?? "User"}',
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _isLoading ? null : _joinGroup,
            icon:
                _isLoading
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.group_add),
            label: Text(_isLoading ? 'Joining...' : 'Join Group'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.all(16),
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// Study Group Detail Page - Shows the group after creation/joining
class StudyGroupDetailPage extends StatefulWidget {
  final StudyGroup group;

  const StudyGroupDetailPage({super.key, required this.group});

  @override
  State<StudyGroupDetailPage> createState() => _StudyGroupDetailPageState();
}

class _StudyGroupDetailPageState extends State<StudyGroupDetailPage> {
  bool _isDeleting = false;
  bool _isVerifyingAccess = true;
  bool _hasAccess = false;

  @override
  void initState() {
    super.initState();
    _verifyAccess();
  }

  Future<void> _verifyAccess() async {
    final currentUserName = Session.userName ?? 'Unknown';
    final currentUserID = (Session.userID?.toString() ?? '').trim();

    try {
      // Check if user is the creator - creators always have access
      if (widget.group.creatorName.trim().toLowerCase() ==
          currentUserName.trim().toLowerCase()) {
        if (mounted) {
          setState(() {
            _hasAccess = true;
            _isVerifyingAccess = false;
          });
        }
        return;
      }

      // Check if user is in members list (use local data, no backend call needed)
      final membersList =
          widget.group.members
              .split(',')
              .map((m) => m.trim())
              .where((m) => m.isNotEmpty)
              .toList();

      print('[StudyGroupDetailPage] Checking membership');
      print('[StudyGroupDetailPage] Members: $membersList');
      print('[StudyGroupDetailPage] Current user: $currentUserName');

      bool isMember = false;
      for (final member in membersList) {
        if (member.toLowerCase() == currentUserName.toLowerCase()) {
          isMember = true;
          break;
        }
        if (currentUserID.isNotEmpty && member == currentUserID) {
          isMember = true;
          break;
        }
      }

      if (mounted) {
        setState(() {
          _hasAccess = isMember;
          _isVerifyingAccess = false;
        });

        if (!isMember) {
          print('[StudyGroupDetailPage] Access DENIED');
          // Show access denied dialog
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted) {
              showDialog(
                context: context,
                barrierDismissible: false,
                builder:
                    (context) => AlertDialog(
                      title: const Row(
                        children: [
                          Icon(Icons.lock_outline, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Access Denied'),
                        ],
                      ),
                      content: const Text(
                        'You need to be a member to view this group. Please use the invite code to join first.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            Navigator.pop(context);
                          },
                          child: const Text('OK'),
                        ),
                      ],
                    ),
              );
            }
          });
        }
      }
    } catch (e) {
      print('Error verifying access: $e');
      // Continue anyway if verification fails
      if (mounted) {
        setState(() {
          _hasAccess = true; // Allow access on error to avoid blocking users
          _isVerifyingAccess = false;
        });
      }
    }
  }

  // Helper function to filter out sensitive info (emails, IDs) from member display
  String _getDisplayName(String member) {
    final trimmed = member.trim();
    // Filter out emails (contains @)
    if (trimmed.contains('@')) return '';
    // Filter out numeric IDs (all digits)
    if (trimmed.isEmpty || int.tryParse(trimmed) != null) return '';
    // Filter out 'You' marker
    if (trimmed.toLowerCase() == 'you') return '';
    return trimmed;
  }

  Future<void> _deleteGroup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete Group?'),
            content: Text(
              'Are you sure you want to delete "${widget.group.name}" and all its contents? This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );

    if (confirmed != true) return;

    setState(() => _isDeleting = true);

    try {
      final service = StudyGroupService();
      await service.deleteGroup(
        groupId: widget.group.groupId,
        creatorName: widget.group.creatorName,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group deleted successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error deleting group: $e')));
      setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Show loading while verifying access - don't show any group info
    if (_isVerifyingAccess) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(title: const Text('Study Group'), elevation: 0),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Verifying access...'),
            ],
          ),
        ),
      );
    }

    // Don't show ANY content if user doesn't have access - security first!
    if (!_hasAccess) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(title: const Text('Study Group'), elevation: 0),
        body: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 72, color: Colors.red.shade400),
                const SizedBox(height: 20),
                const Text(
                  'Access Denied',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'You do not have permission to view this group\'s details or invite code.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Please use a valid invite code to join this group first.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Go Back'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final currentUserName = Session.userName ?? 'Unknown';
    final isCreator = widget.group.creatorName == currentUserName;

    var membersList =
        widget.group.members.isEmpty
            ? <String>[]
            : widget.group.members
                .split(',')
                .map((m) => m.trim())
                .where((m) => m.isNotEmpty)
                .toList();

    // Normalize members: replace 'You' with actual username if it's the current user
    membersList =
        membersList.map((member) {
          if (member.toLowerCase() == 'you') {
            return currentUserName;
          }
          return member;
        }).toList();

    // Remove duplicates (in case both 'You' and username exist)
    membersList = membersList.toSet().toList();

    // Filter out sensitive info (emails, IDs) and empty names
    membersList =
        membersList
            .map(_getDisplayName)
            .where((m) => m.isNotEmpty)
            .toSet()
            .toList();
    final topicsList =
        widget.group.topics.isEmpty
            ? <String>[]
            : widget.group.topics
                .split(',')
                .map((t) => t.trim())
                .where((t) => t.isNotEmpty)
                .toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(widget.group.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              // Copy invite code to clipboard
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Invite Code: ${widget.group.inviteCode}'),
                  action: SnackBarAction(
                    label: 'Copy',
                    onPressed: () {
                      // In real app, use Clipboard.setData
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied to clipboard!')),
                      );
                    },
                  ),
                  duration: const Duration(seconds: 5),
                ),
              );
            },
            tooltip: 'Share Invite Code',
          ),
          if (isCreator)
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: _isDeleting ? null : _deleteGroup,
              tooltip: 'Delete Group',
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Card with Group Info
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primary,
                    theme.colorScheme.primary.withOpacity(0.7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.groups,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.group.name,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${membersList.length} ${membersList.length == 1 ? 'Member' : 'Members'}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (widget.group.description.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      widget.group.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withOpacity(0.95),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.vpn_key,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Code: ${widget.group.inviteCode}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Topics Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Topics',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        topicsList.map((topic) {
                          return Chip(
                            label: Text(topic.trim()),
                            backgroundColor: theme.colorScheme.primaryContainer,
                            labelStyle: TextStyle(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        }).toList(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Members Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Members',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...membersList.isEmpty
                      ? [
                        const Text(
                          'No members yet',
                          style: TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ]
                      : membersList.map((member) {
                        final isCurrentUser = member == currentUserName;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  isCurrentUser
                                      ? Colors.green.shade100
                                      : theme.colorScheme.primaryContainer,
                              child: Text(
                                member.isNotEmpty
                                    ? member[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color:
                                      isCurrentUser
                                          ? Colors.green.shade700
                                          : theme
                                              .colorScheme
                                              .onPrimaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              member,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            trailing:
                                isCurrentUser
                                    ? Chip(
                                      label: const Text('You'),
                                      backgroundColor: Colors.green.shade100,
                                      labelStyle: TextStyle(
                                        color: Colors.green.shade700,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    )
                                    : null,
                          ),
                        );
                      }),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Action Buttons
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (context) => MessagesScreen(
                                groupId: widget.group.groupId,
                                groupName: widget.group.name,
                                members: widget.group.members,
                                creatorName: widget.group.creatorName,
                              ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.message),
                    label: const Text('Group Chat'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Starting video call...')),
                      );
                    },
                    icon: const Icon(Icons.video_call),
                    label: const Text('Start Meeting'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Opening resources...')),
                      );
                    },
                    icon: const Icon(Icons.folder),
                    label: const Text('Shared Resources'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
