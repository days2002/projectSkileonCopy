import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import '../models/direct_message.dart';
import '../services/direct_messaging_service.dart';
import '../session.dart';

class DirectChatScreen extends StatefulWidget {
  final Conversation conversation;

  const DirectChatScreen({super.key, required this.conversation});

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final DirectMessagingService _dmService = DirectMessagingService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  List<DirectMessage> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _error;
  String? _wallpaperPath;

  @override
  void initState() {
    super.initState();
    _loadWallpaper();
    _initializeChat();
  }

  Future<void> _initializeChat() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      // Connect to SignalR if not already connected
      if (!_dmService.isConnected) {
        await _dmService.connectToDirectMessaging();
      }

      // Join the conversation
      await _dmService.joinConnection(widget.conversation.connectionId);

      // Load message history
      final messages = await _dmService.getConversationHistory(
        widget.conversation.connectionId,
      );

      print('[DM Chat] Loaded ${messages.length} messages');

      // Mark messages as read
      try {
        await _dmService.markDirectMessagesAsRead(
          widget.conversation.connectionId,
        );
      } catch (e) {
        // Not critical if this fails
        print('[DM Chat] Could not mark as read: $e');
      }

      setState(() {
        _messages = messages;
        _isLoading = false;
      });

      // Scroll to bottom
      _scrollToBottom();

      // Listen for incoming messages
      _dmService.onMessageReceived.listen((message) {
        if (message.connectionId == widget.conversation.connectionId) {
          setState(() {
            _messages.add(message);
          });
          _scrollToBottom();

          // Mark as read if we're viewing this conversation
          if (message.senderId != Session.userID) {
            _dmService.markDirectMessagesAsRead(
              widget.conversation.connectionId,
            );
          }
        }
      });

      // Listen for errors
      _dmService.onError.listen((error) {
        _showSnackBar(error, isError: true);
      });
    } catch (e) {
      print('[DM Chat] Error initializing chat: $e');
      setState(() {
        _error = 'Failed to initialize chat: $e';
        _isLoading = false;
      });
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final messageText = _messageController.text.trim();
    if (messageText.isEmpty) return;

    _messageController.clear();

    setState(() {
      _isSending = true;
    });

    try {
      await _dmService.sendDirectMessage(
        widget.conversation.connectionId,
        messageText,
      );
    } catch (e) {
      print('[DM Chat] Error sending message: $e');
      _showSnackBar('Failed to send message: $e', isError: true);
      // Re-add the message to the text field if sending failed
      _messageController.text = messageText;
    } finally {
      setState(() {
        _isSending = false;
      });
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _loadWallpaper() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final wallpaperKey = 'dm_wallpaper_${widget.conversation.connectionId}';
      final savedPath = prefs.getString(wallpaperKey);

      if (savedPath != null && await File(savedPath).exists()) {
        setState(() {
          _wallpaperPath = savedPath;
        });
      }
    } catch (e) {
      print('[DM Chat] Error loading wallpaper: $e');
    }
  }

  Future<void> _pickWallpaper() async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _wallpaperPath = pickedFile.path;
        });

        // Save wallpaper path for this conversation
        final prefs = await SharedPreferences.getInstance();
        final wallpaperKey = 'dm_wallpaper_${widget.conversation.connectionId}';
        await prefs.setString(wallpaperKey, pickedFile.path);

        _showSnackBar('Wallpaper updated');
      }
    } catch (e) {
      print('[DM Chat] Error picking wallpaper: $e');
      _showSnackBar('Failed to set wallpaper', isError: true);
    }
  }

  Future<void> _removeWallpaper() async {
    try {
      setState(() {
        _wallpaperPath = null;
      });

      // Remove wallpaper path from storage
      final prefs = await SharedPreferences.getInstance();
      final wallpaperKey = 'dm_wallpaper_${widget.conversation.connectionId}';
      await prefs.remove(wallpaperKey);

      _showSnackBar('Wallpaper removed');
    } catch (e) {
      print('[DM Chat] Error removing wallpaper: $e');
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.conversation.otherUserName),
            Text(
              'Online',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Colors.white70),
            ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          PopupMenuButton(
            itemBuilder:
                (context) => [
                  PopupMenuItem(
                    onTap: _pickWallpaper,
                    child: const Row(
                      children: [
                        Icon(Icons.image),
                        SizedBox(width: 8),
                        Text('Set Wallpaper'),
                      ],
                    ),
                  ),
                  if (_wallpaperPath != null)
                    PopupMenuItem(
                      onTap: _removeWallpaper,
                      child: const Row(
                        children: [
                          Icon(Icons.delete),
                          SizedBox(width: 8),
                          Text('Remove Wallpaper'),
                        ],
                      ),
                    ),
                ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_error != null)
            Container(
              color: Colors.red.withOpacity(0.1),
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.error, color: Colors.red),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Container(
              decoration:
                  _wallpaperPath != null
                      ? BoxDecoration(
                        image: DecorationImage(
                          image: FileImage(File(_wallpaperPath!)),
                          fit: BoxFit.cover,
                        ),
                      )
                      : null,
              child:
                  _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _messages.isEmpty
                      ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No messages yet',
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(color: Colors.grey[600]),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Start a conversation!',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: Colors.grey[500]),
                            ),
                          ],
                        ),
                      )
                      : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final isMe = message.senderId == Session.userID;

                          return Align(
                            alignment:
                                isMe
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment:
                                  isMe
                                      ? CrossAxisAlignment.end
                                      : CrossAxisAlignment.start,
                              children: [
                                if (!isMe &&
                                    index > 0 &&
                                    _messages[index - 1].senderId !=
                                        message.senderId)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 12,
                                      top: 8,
                                      bottom: 4,
                                    ),
                                    child: Text(
                                      message.senderName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: Colors.grey[600]),
                                    ),
                                  ),
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        isMe
                                            ? Colors.blue[400]
                                            : Colors.grey[300],
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        message.content,
                                        style: TextStyle(
                                          color:
                                              isMe
                                                  ? Colors.white
                                                  : Colors.black,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _formatTime(message.timestamp),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color:
                                                  isMe
                                                      ? Colors.white70
                                                      : Colors.grey[600],
                                            ),
                                          ),
                                          if (isMe && message.isRead) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.done_all,
                                              size: 12,
                                              color: Colors.white70,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
            ),
          ),
          Container(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.emoji_emotions_outlined),
                        onPressed: () {
                          // Emoji picker can be added here
                        },
                      ),
                    ),
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    enabled: !_isSending,
                  ),
                ),
                const SizedBox(width: 12),
                FloatingActionButton(
                  onPressed: _isSending ? null : _sendMessage,
                  mini: true,
                  child:
                      _isSending
                          ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                          : const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDate = DateTime(dateTime.year, dateTime.month, dateTime.day);

    if (messageDate == today) {
      return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } else if (messageDate == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    } else {
      return '${dateTime.month}/${dateTime.day}/${dateTime.year.toString().substring(2)}';
    }
  }
}
