import 'package:flutter/material.dart';

class SharedContentScreen extends StatelessWidget {
  final int groupId;
  const SharedContentScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shared Content')),
      body: Center(child: Text('Shared Content for groupId: $groupId')),
    );
  }
}
