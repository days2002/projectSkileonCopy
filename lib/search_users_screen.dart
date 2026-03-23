import 'dart:async';
import 'package:flutter/material.dart';
import 'api_connections.dart';
import 'session.dart';
import 'accountScreen.dart';
import 'widgets/loading_transition.dart';
import 'models/service_request.dart';

class SearchUsersScreen extends StatefulWidget {
  const SearchUsersScreen({super.key});

  @override
  State<SearchUsersScreen> createState() => _SearchUsersScreenState();
}

class _SearchUsersScreenState extends State<SearchUsersScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  List<Map<String, dynamic>> _results = [];
  bool _isLoading = false;
  String? _error;
  SkillCategory? _selectedSkill;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _search(_controller.text.trim(), _selectedSkill);
    });
  }

  Future<void> _search(String query, SkillCategory? skill) async {
    // If both query and skill are empty, clear results
    if (query.isEmpty && skill == null) {
      setState(() {
        _results = [];
        _error = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = APIConnections();
      final allUsers = await api.getAllUsers();

      final filtered =
          allUsers.where((user) {
            // Filter by name if query is provided
            if (query.isNotEmpty) {
              final name = (user['name'] ?? '').toString().toLowerCase();
              if (!name.contains(query.toLowerCase())) {
                return false;
              }
            }

            // Filter by skill if selected
            if (skill != null) {
              final userSkillId = user['skillID'] ?? user['skillId'];
              if (userSkillId == null || userSkillId != skill.id) {
                return false;
              }
            }

            return true;
          }).toList();

      setState(() {
        _results = filtered;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _sendRequest(int targetUserId) async {
    try {
      final api = APIConnections();

      await api.sendConnectionRequest(
        senderId: Session.userID ?? 1,
        receiverId: targetUserId,
        message: "Hey, let's connect!",
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connection request sent'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Send failed: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find Users')),
      body: Column(
        children: [
          // Skill Category Selection
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[100],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Filter by Skill',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 100,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: SkillCategory.allSkills.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        // "All Skills" option
                        return _buildSkillChip(
                          label: 'All Skills',
                          icon: '🌐',
                          isSelected: _selectedSkill == null,
                          onTap: () {
                            setState(() {
                              _selectedSkill = null;
                            });
                            _search(_controller.text.trim(), null);
                          },
                        );
                      }
                      final skill = SkillCategory.allSkills[index - 1];
                      return _buildSkillChip(
                        label: skill.name,
                        icon: skill.icon,
                        isSelected: _selectedSkill?.id == skill.id,
                        onTap: () {
                          setState(() {
                            _selectedSkill = skill;
                          });
                          _search(_controller.text.trim(), skill);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          // Name Search
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              decoration: const InputDecoration(
                hintText: 'Search by name...',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: LoadingTransition(
              isLoading: _isLoading,
              child:
                  _error != null
                      ? Center(
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      )
                      : _results.isEmpty
                      ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _selectedSkill == null && _controller.text.isEmpty
                                  ? 'Select a skill or search by name'
                                  : 'No users found',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      )
                      : ListView.builder(
                        itemCount: _results.length,
                        itemBuilder: (context, index) {
                          final user = _results[index];
                          final name = user['name'] ?? 'Unknown';
                          final userId =
                              user['userID'] ?? user['userId'] ?? user['id'];
                          final userSkillId = user['skillID'] ?? user['skillId'];
                          final userSkill = userSkillId != null
                              ? SkillCategory.getById(userSkillId)
                              : null;

                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(12),
                              leading:
                                  userSkill != null
                                      ? CircleAvatar(
                                        backgroundColor: Colors.blue[100],
                                        child: Text(
                                          userSkill.icon,
                                          style: const TextStyle(fontSize: 24),
                                        ),
                                      )
                                      : CircleAvatar(
                                        backgroundColor: Colors.grey[300],
                                        child: const Icon(Icons.person),
                                      ),
                              title: GestureDetector(
                                child: Text(
                                  name,
                                  style: const TextStyle(
                                    color: Colors.blue,
                                    decoration: TextDecoration.underline,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                onTap: () {
                                  if (userId != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (_) => AccountScreen(
                                              userID: userId,
                                              userName: name,
                                            ),
                                      ),
                                    );
                                  }
                                },
                              ),
                              subtitle:
                                  userSkill != null
                                      ? Text(
                                        userSkill.name,
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 12,
                                        ),
                                      )
                                      : null,
                              trailing: OutlinedButton(
                                onPressed:
                                    userId == null
                                        ? null
                                        : () => _sendRequest(userId),
                                child: const Text('Connect'),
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

  Widget _buildSkillChip({
    required String label,
    required String icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.blue : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? Colors.blue : Colors.grey[300]!,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                icon,
                style: const TextStyle(fontSize: 28),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.black,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 12,
                ),
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
