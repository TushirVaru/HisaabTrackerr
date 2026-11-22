import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Wiring check: zero unwired controls and zero forbidden patterns', () {
    final rules = <String, RegExp>{
      'empty callback': RegExp(r'on[A-Z]\w*\s*:\s*\(\s*[^)]*\)\s*(\{\s*\}|=>\s*null)'),
      'TODO/FIXME/unimplemented': RegExp(r'\b(TODO|FIXME|UnimplementedError)\b'),
      'fake delay': RegExp(r'Future\.delayed\('),
      'mock/dummy/sample data': RegExp(r'\b(mock|dummy|sampleData|fakeData|lorem)\w*', caseSensitive: false),
    };

    var violations = 0;
    var unwiredCount = 0;
    final ids = <String>{};

    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('core${Platform.pathSeparator}dev')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (l.contains('// ok:')) continue; // deliberate exception, must state why
        for (final e in rules.entries) {
          if (e.value.hasMatch(l)) {
            violations++;
            stderr.writeln('${f.path}:${i + 1}: ${e.key}: ${l.trim()}');
          }
        }
        final m = RegExp(r"unwired\([^,]+,\s*'([^']+)'").firstMatch(l);
        if (m != null) {
          unwiredCount++;
          ids.add(m.group(1)!);
        }
      }
    }

    print('violations: $violations   unwired controls: $unwiredCount');
    if (ids.isNotEmpty) print(ids.toList()..sort());

    expect(violations, 0, reason: 'Expected 0 code quality / mock / empty callback violations in lib/');
    expect(unwiredCount, 0, reason: 'Expected 0 unwired controls in lib/');
  });
}
