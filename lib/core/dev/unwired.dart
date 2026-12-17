import 'package:flutter/material.dart';

/// Displays a placeholder notice when an unwired feature is tapped.
void unwired(BuildContext context, String feature) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Feature "$feature" is not wired yet')),
  );
}
