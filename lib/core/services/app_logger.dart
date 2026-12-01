import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Persistent local activity & application logger.
/// Records all user actions, navigation events, DB operations, and errors to `hisaab_activity.log`.
class AppLogger {
  AppLogger._();
  static final AppLogger instance = AppLogger._();

  static const int _maxBytes = 2 * 1024 * 1024; // 2 MB cap
  File? _logFile;
  final List<String> _buffer = [];
  bool _isFlushing = false;

  Future<File> _resolveLogFile() async {
    if (_logFile != null) return _logFile!;
    try {
      final dbDir = await getDatabasesPath();
      final appDir = Directory(p.dirname(dbDir));
      if (!await appDir.exists()) {
        await appDir.create(recursive: true);
      }
      _logFile = File(p.join(appDir.path, 'hisaab_activity.log'));
    } catch (_) {
      _logFile = File(p.join(Directory.systemTemp.path, 'hisaab_activity.log'));
    }
    return _logFile!;
  }

  void log(
    String category,
    String action, {
    Map<String, dynamic>? details,
    String level = 'INFO',
  }) {
    final ts = DateTime.now().toIso8601String();
    final detailStr = (details != null && details.isNotEmpty)
        ? ' | ${details.entries.map((e) => '${e.key}=${e.value}').join(', ')}'
        : '';
    final line = '[$ts] [$level] [$category] $action$detailStr';
    _buffer.add(line);
    if (kDebugMode) {
      debugPrint(line);
    }
    _scheduleFlush();
  }

  /// Records a route navigation event to the activity log.
  void logNavigation(String event, String route) {
    log('NAV', event, details: {'route': route});
  }

  /// Records an error and top stack frames to the activity log.
  void logError(String source, Object error, [StackTrace? stack]) {
    log(
      'ERROR',
      source,
      level: 'ERROR',
      details: {
        'error': error.toString(),
        if (stack != null) 'stack': stack.toString().split('\n').take(3).join(' | '),
      },
    );
  }

  void _scheduleFlush() {
    if (_isFlushing) return;
    _isFlushing = true;
    Future.microtask(_flush);
  }

  Future<void> _flush() async {
    try {
      while (_buffer.isNotEmpty) {
        final chunk = List<String>.from(_buffer);
        _buffer.clear();
        final file = await _resolveLogFile();
        if (await file.exists()) {
          final len = await file.length();
          if (len > _maxBytes) {
            final lines = await file.readAsLines();
            final kept = lines.length > 500 ? lines.sublist(lines.length - 500) : lines;
            await file.writeAsString('${kept.join('\n')}\n');
          }
        }
        await file.writeAsString('${chunk.join('\n')}\n', mode: FileMode.append, flush: true);
      }
    } catch (_) {
      // Never crash app on logging failure
    } finally {
      _isFlushing = false;
    }
  }

  Future<String> getLogFilePath() async {
    final file = await _resolveLogFile();
    return file.path;
  }

  Future<String> readLogs({int maxLines = 300}) async {
    await _flush();
    try {
      final file = await _resolveLogFile();
      if (!await file.exists()) return 'No activity logs recorded yet.';
      final lines = await file.readAsLines();
      if (lines.isEmpty) return 'No activity logs recorded yet.';
      final tail = lines.length > maxLines ? lines.sublist(lines.length - maxLines) : lines;
      return tail.reversed.join('\n');
    } catch (e) {
      return 'Unable to read logs: $e';
    }
  }

  Future<void> clearLogs() async {
    _buffer.clear();
    try {
      final file = await _resolveLogFile();
      if (await file.exists()) {
        await file.writeAsString('');
      }
      log('SYSTEM', 'Activity logs cleared');
    } catch (_) {}
  }
}
