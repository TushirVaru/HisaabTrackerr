import 'package:flutter/material.dart';

/// Hisaab placeholder screen - will implement in Phase 1
/// Lightweight placeholder view for upcoming Hisaab sub-screens.
class HisaabPlaceholderScreen extends StatelessWidget {
  const HisaabPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hisaab'),
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet,
              size: 80,
              color: Colors.indigo,
            ),
            SizedBox(height: 16),
            Text(
              'Hisaab - Personal Expenses',
              style: TextStyle(fontSize: 18),
            ),
            SizedBox(height: 8),
            Text(
              'Coming in Phase 1',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}