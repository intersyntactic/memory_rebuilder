import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'transcript_line.dart';

/// One turn of an episode: who said it and what.
typedef EpisodeTurn = ({Speaker speaker, String text});

/// A new lower-case version 4 UUID.
String newUuid([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final hex = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Writes [turns] as a Claude Code session under [home], for an instance
/// run in [work] to resume as its own past. Returns the session id.
///
/// The person's turns become user messages and the assistant's become its
/// own replies, chained in order, the way Claude Code stores a session.
String writeReplayedSession({
  required Directory home,
  required Directory work,
  required String model,
  required List<EpisodeTurn> turns,
  Random? random,
}) {
  final cwd = work.resolveSymbolicLinksSync();
  final project = Directory(
    '${home.path}/.claude/projects/${cwd.replaceAll(RegExp('[/.]'), '-')}',
  )..createSync(recursive: true);
  final session = newUuid(random);
  String? previous;
  final lines = <String>[];
  for (final (i, turn) in turns.indexed) {
    final uuid = newUuid(random);
    final role = switch (turn.speaker) {
      Speaker.person => 'user',
      Speaker.claude => 'assistant',
    };
    lines.add(
      jsonEncode({
        'parentUuid': previous,
        'isSidechain': false,
        'userType': 'external',
        'cwd': cwd,
        'sessionId': session,
        'version': '2.0.0',
        'type': role,
        'message': switch (turn.speaker) {
          Speaker.person => {'role': role, 'content': turn.text},
          Speaker.claude => {
            'id': 'msg_${i.toString().padLeft(24, '0')}',
            'type': 'message',
            'role': role,
            'model': model,
            'content': [
              {'type': 'text', 'text': turn.text},
            ],
            'stop_reason': 'end_turn',
            'stop_sequence': null,
            'usage': {'input_tokens': 1, 'output_tokens': 1},
          },
        },
        'uuid': uuid,
        'timestamp': DateTime.utc(2026, 12, 24, 8, 0, i).toIso8601String(),
      }),
    );
    previous = uuid;
  }
  File('${project.path}/$session.jsonl')
      .writeAsStringSync('${lines.join('\n')}\n');
  return session;
}
