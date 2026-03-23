// lib/screens/service_request_screen.dart
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'models/service_request.dart';
import 'api_connections.dart';
import 'API_Auth.dart';
import 'session.dart';

/// Screen for creating a new service/help request.
/// Features typeable fields, skill dropdown, and form submission with API integration.
class ServiceRequestScreen extends StatefulWidget {
  const ServiceRequestScreen({super.key});

  @override
  State<ServiceRequestScreen> createState() => _ServiceRequestScreenState();
}

class _ServiceRequestScreenState extends State<ServiceRequestScreen> {
  // Text controllers to capture user input
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _apiConnections = APIConnections();

  SkillCategory? _selectedSkill;
  bool _isSubmitting = false;
  PlatformFile? selectedFile;
  bool isUploadingAttachment = false;

  @override
  void dispose() {
    // Clean up controllers to prevent memory leaks
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212), // Dark app background
      body: SafeArea(
        child: Column(
          children: [
            // Top header with back button and screen title
            _buildHeader(context),

            // Main content area: white card containing form fields and image preview
            _buildFormCard(),

            // Fixed bottom submit button
            _buildSubmitButton(),
          ],
        ),
      ),
    );
  }

  // Builds the top row with back navigation and title
  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: CircleAvatar(
              radius: 20,
              backgroundColor: Colors.grey.shade800,
              child: const Icon(Icons.arrow_back, color: Colors.white),
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            "New Service Request",
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // Main scrollable form inside elevated white card
  Widget _buildFormCard() {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTextField(
                  controller: _titleController,
                  label: "Title",
                  hint: "e.g. Need help with essay structure",
                ),
                const SizedBox(height: 20),
                _buildTextField(
                  controller: _descriptionController,
                  label: "Description",
                  hint: "Explain your issue in detail...",
                  isMultiline: true,
                ),
                const SizedBox(height: 20),
                _buildSkillDropdown(),
                const SizedBox(height: 30),

                // Visual attachment preview (will support images, screenshots, diagrams)
                _buildAttachmentPicker(),

                const SizedBox(height: 16),
                const Text(
                  "Attachments help others understand your problem faster",
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Placeholder for future image attachment preview
  Widget _buildAttachmentPicker() {
    if (selectedFile != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.blue.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.blue, width: 2),
        ),
        child: Row(
          children: [
            Icon(Icons.attach_file, color: Colors.blue, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selectedFile!.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      overflow: TextOverflow.ellipsis,
                    ),
                    maxLines: 1,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _getFileSize(selectedFile!.size),
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.red),
              onPressed: _clearSelectedFile,
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: _pickFile,
      child: Container(
        width: double.infinity,
        height: 120,
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E0E0), width: 1.5),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.attach_file, size: 48, color: Colors.grey.shade500),
              const SizedBox(height: 12),
              Text(
                "Tap to add attachment",
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                "PDF, image, document, etc.",
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles();
      if (result != null && result.files.isNotEmpty) {
        setState(() {
          selectedFile = result.files.first;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error picking file: $e')));
    }
  }

  void _clearSelectedFile() {
    setState(() {
      selectedFile = null;
    });
  }

  String _getFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // Submit button with form validation and feedback
  Widget _buildSubmitButton() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _isSubmitting ? null : _submitRequest,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            elevation: 4,
            disabledBackgroundColor: Colors.grey,
          ),
          child:
              _isSubmitting
                  ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                  : const Text(
                    "Submit Request",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
        ),
      ),
    );
  }

  // Handles form submission with validation
  Future<void> _submitRequest() async {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    // Basic required field validation
    if (title.isEmpty || description.isEmpty || _selectedSkill == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please fill in all fields and select a skill"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (Session.userID == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please log in to create a service request"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Step 1: Create service request first (without attachment)
      final response = await _apiConnections.createServiceRequest(
        userId: Session.userID!,
        title: title,
        description: description,
        skillId: _selectedSkill!.id,
      );
      
      print('DEBUG ServiceRequestScreen: Request created, response: $response');

      // Step 2: Upload attachment if selected
      if (selectedFile != null) {
        try {
          // Extract connection ID from response
          final connectionId =
              response['connectionId'] ??
              response['ConnectionId'] ??
              response['connectionID'] ??
              response['id'];

          print('DEBUG ServiceRequestScreen: Extracted connectionId: $connectionId');

          if (connectionId == null) {
            throw Exception('Service request created but no ID returned');
          }

          final bytes = File(selectedFile!.path!).readAsBytesSync();
          print(
            'DEBUG ServiceRequestScreen: Uploading attachment to connectionId $connectionId, file: ${selectedFile!.name}',
          );

          final api = APIAuth();
          final uploadUrl = await api.uploadServiceRequestAttachment(
            connectionId: connectionId is int ? connectionId : int.parse(connectionId.toString()),
            bytes: bytes,
            filename: selectedFile!.name,
          );

          print('DEBUG ServiceRequestScreen: Upload succeeded! URL returned: $uploadUrl');
        } catch (e) {
          // Request was created but attachment failed - still show success but warn user
          print('DEBUG ServiceRequestScreen: Upload failed with error: $e');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Request created but attachment failed: $e'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Request created successfully!"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // Return true to indicate refresh needed
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to create request: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  // Skill dropdown selector
  Widget _buildSkillDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Skill Needed",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8F8F8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E5E5)),
          ),
          child: DropdownButtonFormField<SkillCategory>(
            value: _selectedSkill,
            decoration: const InputDecoration(
              hintText: 'Select a skill category',
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
            items:
                SkillCategory.allSkills.map((skill) {
                  return DropdownMenuItem<SkillCategory>(
                    value: skill,
                    child: Row(
                      children: [
                        Text(skill.icon, style: const TextStyle(fontSize: 20)),
                        const SizedBox(width: 12),
                        Text(skill.name),
                      ],
                    ),
                  );
                }).toList(),
            onChanged: (SkillCategory? newValue) {
              setState(() {
                _selectedSkill = newValue;
              });
            },
          ),
        ),
      ],
    );
  }

  // Reusable labeled TextField with consistent styling
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    bool isMultiline = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: isMultiline ? null : 1,
          minLines: isMultiline ? 4 : 1,
          keyboardType:
              isMultiline ? TextInputType.multiline : TextInputType.text,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade500),
            filled: true,
            fillColor: const Color(0xFFF8F8F8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.blue, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }
}
