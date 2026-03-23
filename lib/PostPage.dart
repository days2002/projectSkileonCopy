import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'API_Auth.dart';
import 'session.dart';
import 'app_constants.dart';

class PostPage extends StatefulWidget {
  const PostPage({super.key});

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  final AudioPlayer player = AudioPlayer();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  bool isLoading = false;
  PlatformFile? selectedFile;
  bool isUploadingAttachment = false;
  int? selectedSkillId;

  Future<void> submitPost() async {
    if (titleController.text.isEmpty || descriptionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    if (selectedSkillId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose a skill for this post')),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final api = APIAuth();
      final int? uid = Session.userID;
      if (uid == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in to create a post.')),
        );
        return;
      }

      // Step 1: Create post first (without attachment)
      final postResponse = await api.createPost(
        uid,
        titleController.text,
        descriptionController.text,
        skillId: selectedSkillId,
      );
      print('DEBUG PostPage: Post created, response: $postResponse');

      // Step 2: Upload attachment if selected
      if (selectedFile != null) {
        try {
          // Extract post ID from response
          final postId =
              postResponse['postId'] ??
              postResponse['postID'] ??
              postResponse['PostId'] ??
              postResponse['id'];

          print('DEBUG PostPage: Extracted postId: $postId');

          if (postId == null) {
            throw Exception('Post created but no ID returned');
          }

          final bytes = File(selectedFile!.path!).readAsBytesSync();
          print(
            'DEBUG PostPage: Uploading attachment to postId $postId, file: ${selectedFile!.name}',
          );

          final uploadUrl = await api.uploadPostAttachment(
            postId: postId is int ? postId : int.parse(postId.toString()),
            bytes: bytes,
            filename: selectedFile!.name,
          );

          print('DEBUG PostPage: Upload succeeded! URL returned: $uploadUrl');
        } catch (e) {
          // Post was created but attachment failed - still show success but warn user
          print('DEBUG PostPage: Upload failed with error: $e');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Post created but attachment failed: $e'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }

      player.play(AssetSource('ClickSound.wav'));
      Navigator.pop(context); // Go back to HomePage, which will refresh posts
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to create post: $e')));
    } finally {
      setState(() {
        isLoading = false;
      });
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Post'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),

      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Title',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Enter post title',
              ),
              maxLength: 50,
            ),
            const SizedBox(height: 16),

            const Text(
              'Skill',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              value: selectedSkillId,
              items:
                  AppConstants.skills
                      .map(
                        (s) => DropdownMenuItem<int>(
                          value: s.id,
                          child: Text(s.name),
                        ),
                      )
                      .toList(),
              onChanged:
                  isLoading
                      ? null
                      : (value) {
                        setState(() {
                          selectedSkillId = value;
                        });
                      },
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Select a skill',
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'Description',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descriptionController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Enter post description',
              ),
              maxLength: 500,
              maxLines: 5,
            ),
            const SizedBox(height: 16),

            const Text(
              'Attachment',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            if (selectedFile == null)
              ElevatedButton.icon(
                onPressed: isLoading ? null : _pickFile,
                icon: const Icon(Icons.attach_file),
                label: const Text('Attach File'),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'File: ${selectedFile!.name}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              overflow: TextOverflow.ellipsis,
                            ),
                            maxLines: 1,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Size: ${(selectedFile!.size / 1024).toStringAsFixed(2)} KB',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: _clearSelectedFile,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),

            Center(
              child: ElevatedButton(
                onPressed: isLoading ? null : submitPost,
                child:
                    isLoading
                        ? const CircularProgressIndicator()
                        : const Text('Create Post'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
