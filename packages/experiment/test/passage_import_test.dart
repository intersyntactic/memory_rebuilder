import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

const hash = '779086871cabf5ea0707daba0cb05092c319a1c235d8ee38df8c8fd31c4a6c79';

String listOf(String rows, {int lines = 6}) =>
    '''
# Passages

Source: `/tmp/frozen.jsonl` ($lines lines)
sha256: `$hash`

| Moment | Lines | What happened |
|---|---|---|
$rows''';

String typed(String text) => jsonEncode({
  'type': 'user',
  'message': {'content': text},
});

String toolResult(String text) => jsonEncode({
  'type': 'user',
  'message': {
    'content': [
      {'type': 'tool_result', 'content': text},
    ],
  },
});

void main() {
  group('PassagesList.parse', () {
    test('reads source, hash, count and moments', () {
      final list = PassagesList.parse(
        listOf('| One | 1–2 | a |\n| Two, part 1 | 4–5 | b |\n'),
      )!;
      expect(list.transcriptPath, '/tmp/frozen.jsonl');
      expect(list.sha256.hex, hash);
      expect(list.lineCount, 6);
      expect(
        [for (final m in list.moments) (m.title, m.first, m.last)],
        [('One', 1, 2), ('Two, part 1', 4, 5)],
      );
    });

    test('reads a count with a thousands comma', () {
      expect(
        PassagesList.parse(listOf('| A | 1–2 | a |', lines: 3033))!.lineCount,
        3033,
      );
    });

    final refused = {
      'no moments': listOf(''),
      'overlapping ranges': listOf('| A | 1–3 | a |\n| B | 3–4 | b |\n'),
      'a backwards range': listOf('| A | 3–2 | a |\n'),
      'a range past the end': listOf('| A | 5–7 | a |\n'),
      'no hash': listOf('| A | 1–2 | a |\n').replaceFirst('sha256', 'sha'),
    };
    for (final MapEntry(:key, :value) in refused.entries) {
      test('gives null for $key', () {
        expect(PassagesList.parse(value), isNull);
      });
    }
  });

  group('importEntries', () {
    final list = PassagesList.parse(
      listOf('| First | 2–3 | a |\n| Second | 5–5 | b |\n'),
    )!;
    final lines = [
      'outside, and not JSON: must never be decoded',
      typed('kept'),
      toolResult('private dump'),
      'outside, and not JSON either',
      typed('also kept'),
      typed('outside a range'),
    ];
    final entries = importEntries(list, lines);

    test('starts with one import entry, then one per moment', () {
      expect(
        [for (final e in entries) e.kind],
        [
          ImportKind.memoryRebuilderImport,
          ImportKind.transcriptPassage,
          ImportKind.transcriptPassage,
        ],
      );
    });

    test('chains each entry to the one before', () {
      expect(entries.first.previous, isNull);
      expect(entries[1].previous, entries[0].id);
      expect(entries[2].previous, entries[1].id);
    });

    test('records the transcript and its ranges in the import entry', () {
      final body = JsonObject.decode(entries.first.body);
      expect(body.string('sha256'), hash);
      expect(body.integer('lineCount'), 6);
      expect(body.objects('moments').length, 2);
    });

    test('keeps only rule-passing lines inside the ranges', () {
      final all = entries.skip(1).map((e) => e.body).join();
      expect(all, contains('"kept"'));
      expect(all, contains('also kept'));
      expect(all, isNot(contains('private dump')));
      expect(all, isNot(contains('outside')));
    });

    test('writes entry bytes as the logbook service does', () {
      final second = utf8.decode(entries[1].bytes);
      expect(second, startsWith('transcript-passage\n${entries[0].id.hex}\n{'));
      expect(
        utf8.decode(entries[0].bytes),
        startsWith('memory-rebuilder-import\n-\n{'),
      );
    });
  });
}
