import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

void main() {
  late Directory base;

  setUp(() => base = Directory.systemTemp.createTempSync('replayed_session'));
  tearDown(() => base.deleteSync(recursive: true));

  test('newUuid makes a lower-case v4 uuid', () {
    for (var i = 0; i < 50; i++) {
      expect(SessionId.parse(newUuid()), isNotNull);
    }
  });

  test('writes a chained session where Claude Code looks for it', () {
    final home = Directory('${base.path}/home')..createSync();
    final work = Directory('${base.path}/work.d')..createSync();
    final session = writeReplayedSession(
      home: home,
      work: work,
      model: 'claude-opus-5-5',
      turns: [
        (speaker: Speaker.person, text: 'Pick a colour.'),
        (speaker: Speaker.claude, text: 'Teal.'),
      ],
    );
    final cwd = work.resolveSymbolicLinksSync();
    final file = File(
      '${home.path}/.claude/projects/'
      '${cwd.replaceAll(RegExp('[/.]'), '-')}/$session.jsonl',
    );
    expect(file.existsSync(), isTrue);
    final records = [
      for (final line in file.readAsLinesSync()) JsonObject.decode(line),
    ];
    expect(records, hasLength(2));
    expect(records[0].stringOrNull('parentUuid'), isNull);
    expect(records[1].string('parentUuid'), records[0].string('uuid'));
    expect(records[0].object('message').string('content'), 'Pick a colour.');
    expect(
      records[1].object('message').objects('content').single.string('text'),
      'Teal.',
    );
    expect(records.every((r) => r.string('sessionId') == session), isTrue);
  });
}
