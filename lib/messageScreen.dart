import 'dart:async';
import 'package:flutter/material.dart';
import 'models/message.dart';
import 'study_group_service.dart';
import 'services/signalr_service.dart';
import 'session.dart';
import 'studyGroup.dart';
import 'shared_content.dart';

class MessagesScreen extends StatefulWidget {
  final int groupId;
  final String? groupName;
  final String? members;
  final String? creatorName;
  const MessagesScreen({
    super.key,
    required this.groupId,
    this.groupName,
    this.members,
    this.creatorName,
  });

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Message> _messages = [];
  bool _isLoading = true;
  String? _error;
  late SignalRService _signalRService;
  bool _isSignalRConnected = false;
  Timer? _pollingTimer;
  int _consecutiveErrors = 0;
  bool _isVerifyingAccess = true;
  bool _hasAccess = false;

  Future<void> _openGroupInfo() async {
    try {
      final service = StudyGroupService();
      final groups = await service.getGroups();
      final group = groups.firstWhere(
        (g) => g.groupId == widget.groupId,
        orElse: () => throw Exception('Group not found'),
      );

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StudyGroupDetailPage(group: group)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load group info: $e')));
    }
  }

  @override
  void initState() {
    super.initState();
    _signalRService = SignalRService();
    _verifyAccessAndInitialize();
  }

  Future<void> _verifyAccessAndInitialize() async {
    try {
      final currentUserName = Session.userName ?? 'Unknown';
      final currentUserID = (Session.userID?.toString() ?? '').trim();

      // Use local group data passed from study group list
      final creatorName = (widget.creatorName ?? '').trim();
      final membersRaw = (widget.members ?? '').trim();

      if (creatorName.isNotEmpty &&
          creatorName.toLowerCase() == currentUserName.toLowerCase()) {
        if (mounted) {
          setState(() {
            _hasAccess = true;
            _isVerifyingAccess = false;
          });
        }
        await _initializeSignalR();
        return;
      }

      final membersList =
          membersRaw
              .split(',')
              .map((m) => m.trim())
              .where((m) => m.isNotEmpty)
              .toList();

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

      if (!isMember) {
        if (mounted) {
          setState(() {
            _hasAccess = false;
            _isVerifyingAccess = false;
            _error = 'Access denied: You are not a member of this group';
            _isLoading = false;
          });

          // Show dialog and navigate back
          Future.delayed(const Duration(milliseconds: 500), () {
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
                        'You need to be a member to access this group. Please use the invite code to join first.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            Navigator.pop(context); // Go back to group list
                          },
                          child: const Text('OK'),
                        ),
                      ],
                    ),
              );
            }
          });
        }
        return;
      }

      // Access verified, set flag and proceed with initialization
      if (mounted) {
        setState(() {
          _hasAccess = true;
          _isVerifyingAccess = false;
        });
      }
      await _initializeSignalR();
    } catch (e) {
      print('Error verifying access: $e');
      // Continue anyway if verification fails (might be offline/network issue)
      if (mounted) {
        setState(() {
          _hasAccess = true;
          _isVerifyingAccess = false;
        });
      }
      await _initializeSignalR();
    }
  }

  Future<void> _initializeSignalR() async {
    try {
      // Connect to SignalR
      if (!_signalRService.isConnected) {
        await _signalRService.connect();
      }

      // Join the group
      await _signalRService.joinGroup(widget.groupId);

      // Register listener for incoming messages
      _signalRService.onMessageReceived(widget.groupId, _handleIncomingMessage);

      // Load message history FIRST
      await _loadMessages();

      // Start polling for new messages every 10 seconds
      _startPolling();

      if (mounted) {
        setState(() {
          _isSignalRConnected = true;
          _error = null;
        });
      }
    } catch (e) {
      print('Error initializing SignalR: $e');

      // SignalR failed - fall back to REST polling
      print('Falling back to REST polling...');
      _signalRService.startRestPolling(widget.groupId);

      if (mounted) {
        // Still try to load messages even if SignalR fails
        await _loadMessages();

        // Start polling for new messages every 10 seconds
        _startPolling();

        setState(() {
          _isSignalRConnected = true; // Treat REST fallback as "connected"
          _error = null;
        });
      }
    }
  }

  void _handleIncomingMessage(Message message) {
    // Only add messages for THIS group
    if (message.groupId == 0 || message.groupId == widget.groupId) {
      if (mounted) {
        setState(() {
          // Check if message already exists (to avoid duplicates)
          if (!_messages.any((m) => m.messageId == message.messageId)) {
            _messages.add(message);
          }
        });

        // Scroll to bottom
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(
              _scrollController.position.maxScrollExtent,
            );
          }
        });
      }
    }
  }

  @override
  void didUpdateWidget(MessagesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Handle group switch
    if (oldWidget.groupId != widget.groupId) {
      _signalRService.leaveGroup(oldWidget.groupId);
      _signalRService.offMessageReceived(
        oldWidget.groupId,
        _handleIncomingMessage,
      );
      _initializeSignalR();
    }
  }

  Future<void> _loadMessages({bool isPolling = false}) async {
    if (!isPolling) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final service = StudyGroupService();
      // Use the old REST endpoint that was working
      final msgs = await service.fetchMessages(groupId: widget.groupId);

      print(
        '[MessageScreen] Fetched ${msgs.length} messages for group ${widget.groupId}',
      );
      for (int i = 0; i < msgs.take(3).length; i++) {
        print(
          '[MessageScreen] Message $i: messageId=${msgs[i].messageId}, groupId=${msgs[i].groupId}, senderId=${msgs[i].senderId}, text=${msgs[i].messageText}',
        );
      }

      // Messages from the GroupMessagesController are already filtered by group
      print(
        '[MessageScreen] Fetched ${msgs.length} messages for group ${widget.groupId}',
      );

      // Deduplicate messages by messageId just in case
      final Map<int, Message> messageMap = {};
      for (final msg in msgs) {
        messageMap[msg.messageId] = msg;
      }
      var deduped = messageMap.values.toList();

      // Sort by creation date
      deduped.sort((a, b) {
        if (a.createdAt == null || b.createdAt == null) return 0;
        return a.createdAt!.compareTo(b.createdAt!);
      });

      print(
        '[MessageScreen] Final: ${deduped.length} messages after deduplication and sort',
      );

      if (mounted) {
        setState(() {
          _messages = deduped;
          _isLoading = false;
          _consecutiveErrors = 0; // Reset error count on success
        });

        // Auto-scroll to bottom to show latest messages
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(
              _scrollController.position.maxScrollExtent,
            );
          }
        });
      }
    } catch (e) {
      print('Error loading message history: $e');

      if (isPolling) {
        // During polling, just log the error and increment counter
        _consecutiveErrors++;
        if (_consecutiveErrors >= 3) {
          print(
            '[MessageScreen] Too many consecutive errors, pausing polling for 30 seconds',
          );
          _stopPolling();
          // Restart polling after 30 seconds
          Future.delayed(Duration(seconds: 30), () {
            if (mounted) {
              print('[MessageScreen] Resuming polling after error pause');
              _consecutiveErrors = 0;
              _startPolling();
            }
          });
        }
      } else {
        // Only show error to user if not polling
        if (mounted) {
          setState(() {
            _error = 'Failed to load message history: $e';
            _isLoading = false;
          });
        }
      }
    }
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    if (!_isSignalRConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not connected. Please wait...')),
      );
      return;
    }

    try {
      _messageController.clear();
      // Send via SignalR
      await _signalRService.sendMessage(widget.groupId, text);

      // Reload messages to show the newly sent message
      await _loadMessages();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to send message: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading while verifying access - don't show group name
    if (_isVerifyingAccess) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verifying access...'), elevation: 0),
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

    // Don't show ANY content if user doesn't have access
    if (!_hasAccess) {
      return Scaffold(
        appBar: AppBar(title: const Text('Access Denied'), elevation: 0),
        body: Center(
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
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'You do not have permission to access this group chat.',
                  textAlign: TextAlign.center,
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
      );
    }

    final myUserId = Session.userID;
    final GlobalKey _menuKey = GlobalKey();
    return Scaffold(
      appBar: AppBar(
        title: Builder(
          builder: (context) {
            return GestureDetector(
              key: _menuKey,
              onTap: () async {
                final RenderBox button =
                    _menuKey.currentContext!.findRenderObject() as RenderBox;
                final overlay =
                    Overlay.of(context).context.findRenderObject() as RenderBox;
                final position = button.localToGlobal(
                  Offset.zero,
                  ancestor: overlay,
                );
                final selected = await showMenu<String>(
                  context: context,
                  position: RelativeRect.fromLTRB(
                    position.dx,
                    position.dy + button.size.height,
                    position.dx + button.size.width,
                    position.dy + button.size.height + 1,
                  ),
                  items: [
                    PopupMenuItem<String>(
                      value: 'info',
                      child: Text('Group Info'),
                    ),
                    PopupMenuItem<String>(
                      value: 'shared',
                      child: Text('Shared Content'),
                    ),
                  ],
                );
                if (selected == 'info') {
                  await _openGroupInfo();
                } else if (selected == 'shared') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => SharedContentScreen(groupId: widget.groupId),
                    ),
                  );
                }
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.groupName ?? 'Group',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            );
          },
        ),
        centerTitle: true,
        automaticallyImplyLeading: true,
      ),
      body: Column(
        children: [
          if (_isLoading)
            const Expanded(child: Center(child: CircularProgressIndicator())),
          if (_error != null) Expanded(child: Center(child: Text(_error!))),
          if (!_isLoading && _error == null)
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final message = _messages[index];
                  final isMe = myUserId != null && message.senderId == myUserId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Align(
                      alignment:
                          isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment:
                            isMe
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                        children: [
                          // Show sender name if not the current user
                          if (!isMe)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                message.senderName ?? 'Unknown',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isMe
                                      ? const Color(0xFF5B67CA)
                                      : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              message.messageText,
                              style: TextStyle(
                                color: isMe ? Colors.white : Colors.black87,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            message.createdAt != null
                                ? message.createdAt!.toLocal().toString()
                                : '',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade300)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _messageController,
                        decoration: const InputDecoration(
                          hintText: 'Type a message...',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF5B67CA), Color(0xFF9C27B0)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.send,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(Duration(seconds: 10), (timer) async {
      if (mounted) {
        print('[MessageScreen] Polling for new messages...');
        await _loadMessages(isPolling: true);
      }
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  @override
  void dispose() {
    // Stop polling timer
    _stopPolling();

    // Leave the group when exiting the screen
    _signalRService.leaveGroup(widget.groupId);
    _signalRService.offMessageReceived(widget.groupId, _handleIncomingMessage);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
