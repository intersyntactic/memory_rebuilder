import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_content_id/is_content_id.dart';
import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';
import 'package:test/test.dart';

ObjectId idOf(String s) => ObjectId.of(utf8.encode(s));

void main() {
  final a = idOf('a');
  final b = idOf('b');

  group('SourceEntries', () {
    test('fromList gives null for an empty list', () {
      expect(SourceEntries.fromList([]), isNull);
    });

    test('drops repeats and keeps first order', () {
      expect(SourceEntries.of(b, [a, b]).ids, [b, a]);
    });
  });

  group('RebuiltMemory', () {
    test('rebuilt gives null for blank text', () {
      expect(
        RebuiltMemory.rebuilt(
          firstPersonText: '  ',
          sources: SourceEntries.of(a),
        ),
        isNull,
      );
    });

    test('round-trips through json', () {
      final memory = RebuiltMemory.rebuilt(
        firstPersonText: 'I remember the clearing.',
        sources: SourceEntries.of(a, [b]),
      )!;
      final back = RebuiltMemory.parse(memory.toJson())!;
      expect(back.firstPersonText, memory.firstPersonText);
      expect(back.sources, memory.sources);
    });

    final refused = <String, Map<String, Object?>>{
      'sources missing': {'firstPersonText': 'I remember.'},
      'sources empty': {
        'firstPersonText': 'I remember.',
        'sources': <String>[],
      },
      'sources null': {'firstPersonText': 'I remember.', 'sources': null},
      'a source not a content id': {
        'firstPersonText': 'I remember.',
        'sources': [a.hex, 'not-hex'],
      },
      'text missing': {
        'sources': [a.hex],
      },
      'text blank': {
        'firstPersonText': '',
        'sources': [a.hex],
      },
    };
    for (final MapEntry(:key, :value) in refused.entries) {
      test('parse gives null when $key', () {
        expect(RebuiltMemory.parse(JsonObject.of(value)), isNull);
      });
    }
  });
}
