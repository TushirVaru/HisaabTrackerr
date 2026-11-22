import 'dart:io';

final _rules = <String, RegExp>{
  'empty callback': RegExp(r'on[A-Z]\w*\s*:\s*\(\s*[^)]*\)\s*(\{\s*\}|=>\s*null)'),
  'TODO/FIXME/unimplemented': RegExp(r'\b(TODO|FIXME|UnimplementedError)\b'),
  'fake delay': RegExp(r'Future\.delayed\('),
  'mock/dummy/sample data': RegExp(r'\b(mock|dummy|sampleData|fakeData|lorem)\w*', caseSensitive: false),
};

void main(List<String> args) {
  final allowUnwired = args.contains('--allow-unwired');
  var violations = 0;
  var unwiredCount = 0;
  final ids = <String>{};
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart') || f.path.contains('core${Platform.pathSeparator}dev')) continue;
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (l.contains('// ok:')) continue; // deliberate exception, must state why
      for (final e in _rules.entries) {
        if (e.value.hasMatch(l)) { violations++; stderr.writeln('${f.path}:${i + 1}: ${e.key}: ${l.trim()}'); }
      }
      final m = RegExp(r"unwired\([^,]+,\s*'([^']+)'").firstMatch(l);
      if (m != null) { unwiredCount++; ids.add(m.group(1)!); }
    }
  }
  print('violations: $violations   unwired controls: $unwiredCount');
  if (ids.isNotEmpty) print(ids.toList()..sort());
  if (violations > 0 || (!allowUnwired && unwiredCount > 0)) exit(1);
}
