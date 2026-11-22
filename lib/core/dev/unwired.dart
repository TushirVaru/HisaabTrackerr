import 'package:flutter/material.dart';

void unwired(BuildContext context, String feature) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Feature "$feature" is not wired yet')),
  );
}
