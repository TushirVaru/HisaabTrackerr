import 'package:flutter/material.dart';

// --- Types ---
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Placeholder account model used for prototyping and unwired views.
class DummyAccount {
  final int id;
  final String name;
  final double openingBalanceInRupees;
  final String icon;
  final String? senderIds;

  DummyAccount({
    required this.id,
    required this.name,
    required this.openingBalanceInRupees,
    required this.icon,
    this.senderIds,
  });
}

class TransactionRecord {
  final int? id;
  final int accountId;
  final int? categoryId;
  final double amountInRupees;
  final DateTime date;
  final String? note;
  final String? merchant;
  final bool isPending;
  final bool isUnparsed;
  final bool isDebit;
  final bool isCredit;

  TransactionRecord({
    this.id,
    required this.accountId,
    this.categoryId,
    required this.amountInRupees,
    required this.date,
    this.note,
    this.merchant,
    this.isPending = false,
    this.isUnparsed = false,
    this.isDebit = false,
    this.isCredit = false,
  });
}

class RecordFilter {
  final String? month;
  final int? accountId;
  final int? categoryId;

  RecordFilter({this.month, this.accountId, this.categoryId});
}

// --- Dummy Services for UI-only build ---

class DummyAuthService {
  Future<void> updateUser({required String email, required String password}) async {}
  Future<void> verifyEmailOtp({required String email, required String token, required dynamic type}) async {}
}

class DummyProfileService {
  Future<void> updateProfile({required String username, required bool mustChangeCredentials}) async {}
}

// For the secure_account_screen
final authServiceProvider = Provider((ref) => DummyAuthService());
final profileServiceProvider = Provider((ref) => DummyProfileService());
