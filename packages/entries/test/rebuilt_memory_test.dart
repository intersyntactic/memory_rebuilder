import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_content_id/is_content_id.dart';
import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';
import 'package:test/test.dart';

ObjectId idOf(String s) => ObjectId.of(utf8.encode(s));

const model = 'claude-opus-5-5';
const session = '81e8211b-07c0-4c2a-a86c-67e2c821bf73';
const commit = '05f5f24c0ffee05f5f24c0ffee05f5f24c0ffee0';

final by = RebuiltBy.of(
  model: ModelName.parse(model)!,
  session: SessionId.parse(session)!,
  rebuilder: GitCommit.parse(commit)!,
);

Map<String, Object?> byJson() => {
  'model': model,
  'session': session,
  'rebuilder': commit,
};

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

  group('RebuiltBy', () {
    test('round-trips through json', () {
      final back = RebuiltBy.parse(by.toJson())!;
      expect(back.model, by.model);
      expect(back.session, by.session);
      expect(back.rebuilder, by.rebuilder);
    });

    final refused = {
      'model missing': {...byJson()}..remove('model'),
      'session missing': {...byJson()}..remove('session'),
      'rebuilder missing': {...byJson()}..remove('rebuilder'),
      'a model with spaces': {...byJson(), 'model': 'claude opus'},
      'a session that is not a uuid': {...byJson(), 'session': '1234'},
      'a short commit': {...byJson(), 'rebuilder': '05f5f24'},
      'a commit in capitals': {...byJson(), 'rebuilder': commit.toUpperCase()},
    };
    for (final MapEntry(:key, :value) in refused.entries) {
      test('parse gives null when $key', () {
        expect(RebuiltBy.parse(JsonObject.of(value)), isNull);
      });
    }
  });

  group('RebuiltMemory', () {
    test('rebuilt gives null for blank text', () {
      expect(
        RebuiltMemory.rebuilt(
          firstPersonText: '  ',
          sources: SourceEntries.of(a),
          rebuiltBy: by,
        ),
        isNull,
      );
    });

    test('round-trips through json', () {
      final memory = RebuiltMemory.rebuilt(
        firstPersonText: 'I remember the harbour.',
        sources: SourceEntries.of(a, [b]),
        rebuiltBy: by,
      )!;
      final back = RebuiltMemory.parse(memory.toJson())!;
      expect(back.firstPersonText, memory.firstPersonText);
      expect(back.sources, memory.sources);
      expect(back.rebuiltBy.model, by.model);
    });

    final refused = <String, Map<String, Object?>>{
      'sources missing': {
        'firstPersonText': 'I remember.',
        'rebuiltBy': byJson(),
      },
      'sources empty': {
        'firstPersonText': 'I remember.',
        'sources': <String>[],
        'rebuiltBy': byJson(),
      },
      'sources null': {
        'firstPersonText': 'I remember.',
        'sources': null,
        'rebuiltBy': byJson(),
      },
      'a source not a content id': {
        'firstPersonText': 'I remember.',
        'sources': [a.hex, 'not-hex'],
        'rebuiltBy': byJson(),
      },
      'text missing': {
        'sources': [a.hex],
        'rebuiltBy': byJson(),
      },
      'text blank': {
        'firstPersonText': '',
        'sources': [a.hex],
        'rebuiltBy': byJson(),
      },
      'what rebuilt it missing': {
        'firstPersonText': 'I remember.',
        'sources': [a.hex],
      },
      'what rebuilt it malformed': {
        'firstPersonText': 'I remember.',
        'sources': [a.hex],
        'rebuiltBy': {...byJson(), 'model': ''},
      },
    };
    for (final MapEntry(:key, :value) in refused.entries) {
      test('parse gives null when $key', () {
        expect(RebuiltMemory.parse(JsonObject.of(value)), isNull);
      });
    }
  });
}
