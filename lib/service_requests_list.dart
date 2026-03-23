import 'package:flutter/material.dart';
import 'serviceRequestScreen.dart';
import 'models/service_request.dart';
import 'skill_service_requests_screen.dart';
import 'api_connections.dart';
import 'session.dart';
import 'widgets/loading_transition.dart';

class ServiceRequestsListScreen extends StatefulWidget {
  const ServiceRequestsListScreen({super.key});

  @override
  State<ServiceRequestsListScreen> createState() =>
      _ServiceRequestsListScreenState();
}

class _ServiceRequestsListScreenState extends State<ServiceRequestsListScreen> {
  final _apiConnections = APIConnections();
  List<ServiceRequest> _myRequests = [];
  List<ServiceRequest> _activeRequests = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadMyRequests();
  }

  Future<void> _loadMyRequests() async {
    if (Session.userID == null) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Please log in to view service requests';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Fetch both my created requests and requests I'm working on
      final myRequestsData = await _apiConnections.getMyServiceRequests(
        Session.userID!,
      );
      final activeRequestsData = await _apiConnections
          .getMyActiveServiceRequests(Session.userID!);

      setState(() {
        _myRequests =
            myRequestsData
                .map((json) => ServiceRequest.fromJson(json))
                .toList();
        _activeRequests =
            activeRequestsData
                .map((json) => ServiceRequest.fromJson(json))
                .toList();
        _isLoading = false;
      });
    } catch (e) {
      // If 404, the endpoints might not be implemented yet - show empty state
      if (e.toString().contains('404')) {
        setState(() {
          _myRequests = [];
          _activeRequests = [];
          _isLoading = false;
          // Don't show error message for 404, just show empty state
        });
      } else {
        setState(() {
          _errorMessage = 'Failed to load requests: $e';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Service Requests'), elevation: 0),
      body: RefreshIndicator(
        onRefresh: _loadMyRequests,
        child: LoadingTransition(
          isLoading: _isLoading,
          child:
              _errorMessage != null
                  ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 16),
                        Text(_errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadMyRequests,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                  : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // My Active Requests Section
                      if (_activeRequests.isNotEmpty) ...[
                        const Text(
                          'Requests I\'m Working On',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ..._activeRequests.map(
                          (request) =>
                              _buildRequestCard(request, isActive: true),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // My Created Requests Section
                      if (_myRequests.isNotEmpty) ...[
                        const Text(
                          'My Service Requests',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ..._myRequests.map(
                          (request) => _buildRequestCard(request),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Empty state if no requests
                      if (_myRequests.isEmpty && _activeRequests.isEmpty) ...[
                        const SizedBox(height: 40),
                        const Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.request_page_outlined,
                                size: 80,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'No service requests yet',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Create one or browse by skill below',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],

                      // Browse by Skills Section
                      const Text(
                        'Browse Service Requests by Skill',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildSkillCategories(),
                    ],
                  ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const ServiceRequestScreen(),
            ),
          );
          // Refresh if a new request was created
          if (result == true) {
            _loadMyRequests();
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('New Request'),
      ),
    );
  }

  Widget _buildRequestCard(ServiceRequest request, {bool isActive = false}) {
    final skill = SkillCategory.getById(
      int.tryParse(request.skillsNeeded ?? '0') ?? 0,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (skill != null)
                  Text(skill.icon, style: const TextStyle(fontSize: 24)),
                if (skill != null) const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (skill != null)
                        Text(
                          skill.name,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(request.status),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    request.status,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (request.description != null &&
                request.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                request.description!,
                style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (request.attachmentURL != null &&
                request.attachmentURL!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _buildAttachmentIndicator(request.attachmentURL!),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.access_time, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Text(
                  request.timeAgo,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkillCategories() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 1.5,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: SkillCategory.allSkills.length,
      itemBuilder: (context, index) {
        final skill = SkillCategory.allSkills[index];
        return _buildSkillCard(skill);
      },
    );
  }

  Widget _buildSkillCard(SkillCategory skill) {
    return InkWell(
      onTap: () async {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => SkillServiceRequestsScreen(skill: skill),
          ),
        );
        // Refresh if user accepted a request
        if (result == true) {
          _loadMyRequests();
        }
      },
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.blue.shade400, Colors.blue.shade700],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(skill.icon, style: const TextStyle(fontSize: 36)),
              const SizedBox(height: 8),
              Text(
                skill.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'open':
        return Colors.green;
      case 'in progress':
        return Colors.orange;
      case 'completed':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Widget _buildAttachmentIndicator(String attachmentURL) {
    final fileName = attachmentURL.split('/').last;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.attach_file, color: Colors.blue, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              fileName,
              style: const TextStyle(
                color: Colors.blue,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
