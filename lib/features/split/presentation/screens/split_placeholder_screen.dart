import 'package:flutter/material.dart';

/// Split placeholder screen - will implement in Phase 4
class SplitPlaceholderScreen extends StatelessWidget {
  const SplitPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Split'),
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.group,
              size: 80,
              color: Colors.green,
            ),
            SizedBox(height: 16),
            Text(
              'Split - Group Expenses',
              style: TextStyle(fontSize: 18),
            ),
            SizedBox(height: 8),
            Text(
              'Coming in Phase 4',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}