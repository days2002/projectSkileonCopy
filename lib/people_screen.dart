import 'package:flutter/material.dart';
import 'api_connections.dart';
import 'session.dart';
import 'search_users_screen.dart';
import 'models/direct_message.dart';
import 'direct_chat_screen.dart';

class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<Map<String, dynamic>> _connections = [];
  List<Map<String, dynamic>> _pendingReceived = [];
  List<Map<String, dynamic>> _pendingSent = [];
  bool _isLoading = true;

  // Cache for user names (core of name fix)
  Map<int, String> _userNameCache = {};
  bool _namesLoaded = false;

  int _readId(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String? _readName(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  Map<String, dynamic>? _readMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    return null;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 0) {
        // Connections tab focused
        _ensureUserNamesLoaded();
      }
    });
    _ensureUserNamesLoaded(); // Load aggressively on start
    _loadData();
  }

  // Load user names efficiently (only once or when needed)
  Future<void> _ensureUserNamesLoaded() async {
    if (_namesLoaded && _userNameCache.isNotEmpty) return;

    try {
      final api = APIConnections();
      final allUsers = await api.getAllUsers();

      setState(() {
        _userNameCache = {
          for (var user in allUsers)
            _readId(
              user['userID'] ?? user['UserID'] ?? user['id'] ?? user['userId'],
            ): (user['name'] ??
                        user['username'] ??
                        user['fullName'] ??
                        user['email']?.split('@')[0] ??
                        'Unknown')
                    .toString(),
        };
        _namesLoaded = true;
      });

      debugPrint(
        'DEBUG: Loaded ${_userNameCache.length} user names into cache',
      );
      if (_userNameCache.isNotEmpty) {
        debugPrint(
          'DEBUG: Sample cache entries: ${_userNameCache.entries.take(5).toList()}',
        );
      }
    } catch (e) {
      debugPrint('Failed to load user names: $e');
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool onlyConnections = false}) async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      final api = APIConnections();
      final userId = Session.userID ?? 0;

      final cons = await api.getMyConnections(userId);

      List<Map<String, dynamic>> received = _pendingReceived;
      List<Map<String, dynamic>> sent = _pendingSent;

      if (!onlyConnections) {
        received = await api.getPendingReceivedRequests(userId);
        sent = await api.getPendingSentRequests(userId);
      }

      debugPrint(
        'DEBUG: Connections count: ${cons.length} | Received: ${received.length} | Sent: ${sent.length}',
      );

      if (cons.isNotEmpty) {
        debugPrint('DEBUG: First accepted connection raw: ${cons.first}');
      } else {
        debugPrint('DEBUG: No accepted connections returned from backend');
      }

      if (!onlyConnections) {
        if (received.isNotEmpty) {
          debugPrint('DEBUG: First received request raw: ${received.first}');
        }
        if (sent.isNotEmpty) {
          debugPrint('DEBUG: First sent request raw: ${sent.first}');
        }
      }

      if (mounted) {
        setState(() {
          _connections = cons;
          if (!onlyConnections) {
            _pendingReceived = received;
            _pendingSent = sent;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Load error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _accept(int connectionId) async {
    final userId = Session.userID ?? 0;
    try {
      await APIConnections().acceptConnectionRequest(connectionId, userId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Accepted'),
            backgroundColor: Colors.green,
          ),
        );

        setState(() {
          _pendingReceived.removeWhere(
            (req) =>
                (req['connectionId'] ?? req['id'] ?? req['requestId']) ==
                connectionId,
          );
        });

        await _loadData(onlyConnections: true);
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Accept failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _reject(int connectionId) async {
    try {
      await APIConnections().rejectConnectionRequest(connectionId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rejected'),
            backgroundColor: Colors.grey,
          ),
        );
        await _loadData();
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Reject failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _disconnect(int connectionId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Disconnect?'),
            content: const Text('Remove this connection?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'Disconnect',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    try {
      await APIConnections().removeConnection(connectionId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Disconnected'),
            backgroundColor: Colors.red,
          ),
        );
        await _loadData(onlyConnections: true);
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to disconnect: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Get the other user's ID from a connection object
  int _getOtherUserId(Map<String, dynamic> conn) {
    final myId = Session.userID ?? 0;

    // Try nested user objects first
    final userA = _readMap(conn['userA'] ?? conn['sender']);
    final userB = _readMap(conn['userB'] ?? conn['receiver']);

    final userAId = _readId(
      userA?['userID'] ?? userA?['userId'] ?? userA?['id'],
    );
    final userBId = _readId(
      userB?['userID'] ?? userB?['userId'] ?? userB?['id'],
    );

    if (userAId != 0 || userBId != 0) {
      if (userAId == myId && userBId != 0) {
        return userBId;
      }
      if (userBId == myId && userAId != 0) {
        return userAId;
      }
    }

    // Fallback to flat ID fields
    final a = _readId(
      conn['UserA_ID'] ??
          conn['userA_ID'] ??
          conn['userA_Id'] ??
          conn['userAId'] ??
          conn['userAID'] ??
          conn['senderId'] ??
          conn['senderID'],
    );
    final b = _readId(
      conn['UserB_ID'] ??
          conn['userB_ID'] ??
          conn['userB_Id'] ??
          conn['userBId'] ??
          conn['userBID'] ??
          conn['receiverId'] ??
          conn['receiverID'],
    );

    return (a == myId) ? b : (b == myId ? a : 0);
  }

  /// Open direct chat with a connection
  void _openDirectChat(
    BuildContext context,
    Map<String, dynamic> conn,
    String otherUserName,
  ) {
    final connectionId =
        conn['connectionId'] ?? conn['id'] ?? conn['connectionID'] ?? 0;
    final otherUserId = _getOtherUserId(conn);

    if (connectionId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error: Invalid connection ID'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final conversation = Conversation(
      connectionId: connectionId,
      otherUserId: otherUserId,
      otherUserName: otherUserName,
      lastMessage: null,
      unreadCount: 0,
      since: DateTime.now(),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DirectChatScreen(conversation: conversation),
      ),
    );
  }

  // Most efficient name logic: always returns the other user's name
  String _getOtherUserName(Map<String, dynamic> conn) {
    final myId = Session.userID ?? 0;

    // Try nested user objects first (common in some APIs)
    final userA = _readMap(conn['userA'] ?? conn['sender']);
    final userB = _readMap(conn['userB'] ?? conn['receiver']);

    final userAId = _readId(
      userA?['userID'] ?? userA?['userId'] ?? userA?['id'],
    );
    final userBId = _readId(
      userB?['userID'] ?? userB?['userId'] ?? userB?['id'],
    );

    final userAName = _readName(
      userA?['name'] ??
          userA?['username'] ??
          userA?['fullName'] ??
          userA?['email']?.split('@')[0],
    );
    final userBName = _readName(
      userB?['name'] ??
          userB?['username'] ??
          userB?['fullName'] ??
          userB?['email']?.split('@')[0],
    );

    if (userAId != 0 || userBId != 0) {
      if (userAId == myId && userBId != 0) {
        return userBName ?? _userNameCache[userBId] ?? 'User $userBId';
      }
      if (userBId == myId && userAId != 0) {
        return userAName ?? _userNameCache[userAId] ?? 'User $userAId';
      }
    }

    // Fallback to flat ID fields
    final a = _readId(
      conn['UserA_ID'] ??
          conn['userA_ID'] ??
          conn['userA_Id'] ??
          conn['userAId'] ??
          conn['userAID'] ??
          conn['senderId'] ??
          conn['senderID'],
    );
    final b = _readId(
      conn['UserB_ID'] ??
          conn['userB_ID'] ??
          conn['userB_Id'] ??
          conn['userBId'] ??
          conn['userBID'] ??
          conn['receiverId'] ??
          conn['receiverID'],
    );

    final otherId = (a == myId) ? b : (b == myId ? a : 0);

    // Direct name fields, if present
    final directName = _readName(
      conn['otherUserName'] ??
          (a == myId
              ? conn['receiverName'] ?? conn['userBName']
              : conn['senderName'] ?? conn['userAName']) ??
          conn['name'] ??
          conn['username'] ??
          conn['fullName'],
    );

    if (directName != null) return directName;

    if (otherId == 0 || otherId == myId) {
      debugPrint(
        'DEBUG: Invalid/self ID in connection: a=$a, b=$b, me=$myId, conn=$conn',
      );
      return 'Unknown User';
    }

    final name = _userNameCache[otherId] ?? 'User $otherId';
    debugPrint('DEBUG: Name lookup for ID $otherId → $name');
    return name;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('People'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Connections'),
            Tab(text: 'Received'),
            Tab(text: 'Sent'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SearchUsersScreen(),
                ),
              ).then((_) => _loadData());
            },
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                onRefresh: _loadData,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Connections tab – accepted users
                    _buildList(
                      items: _connections,
                      emptyText: 'No connections yet.\nSearch to connect!',
                      itemBuilder: (conn) {
                        final name = _getOtherUserName(conn);
                        final username =
                            conn['username'] ?? conn['userName'] ?? 'unknown';

                        final connectionId =
                            conn['connectionId'] ??
                            conn['id'] ??
                            conn['connectionID'] ??
                            0;

                        return ListTile(
                          leading: CircleAvatar(
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : '?',
                            ),
                          ),
                          title: Text(name),
                          subtitle: Text('@$username'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.chat,
                                  color: Colors.blue,
                                ),
                                onPressed: () {
                                  _openDirectChat(context, conn, name);
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.person_remove,
                                  color: Colors.red,
                                ),
                                onPressed:
                                    connectionId != 0
                                        ? () => _disconnect(connectionId)
                                        : null,
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                    // Received tab
                    _buildList(
                      items: _pendingReceived,
                      emptyText: 'No pending received requests',
                      itemBuilder: (req) {
                        final name = _getOtherUserName(req);

                        final connId =
                            req['connectionId'] ??
                            req['id'] ??
                            req['requestId'];

                        if (_connections.any(
                          (c) => (c['connectionId'] ?? c['id']) == connId,
                        )) {
                          return const SizedBox.shrink();
                        }

                        return ListTile(
                          leading: CircleAvatar(child: Text(name[0])),
                          title: Text(name),
                          subtitle: const Text('Wants to connect'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.check,
                                  color: Colors.green,
                                ),
                                onPressed:
                                    connId != null
                                        ? () => _accept(connId)
                                        : null,
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.red,
                                ),
                                onPressed:
                                    connId != null
                                        ? () => _reject(connId)
                                        : null,
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                    // Sent tab
                    _buildList(
                      items: _pendingSent,
                      emptyText: 'No pending sent requests',
                      itemBuilder: (req) {
                        final name = _getOtherUserName(req);
                        final displayName =
                            (name == 'Unknown User' || name == 'User 0')
                                ? 'Pending request'
                                : name;

                        return ListTile(
                          leading: CircleAvatar(child: Text(displayName[0])),
                          title: Text(displayName),
                          subtitle: const Text('Request sent'),
                          trailing: const Icon(
                            Icons.hourglass_empty,
                            color: Colors.orange,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _buildList({
    required List<Map<String, dynamic>> items,
    required String emptyText,
    required Widget Function(Map<String, dynamic>) itemBuilder,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.people_outline, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                emptyText,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) => itemBuilder(items[index]),
    );
  }
}
