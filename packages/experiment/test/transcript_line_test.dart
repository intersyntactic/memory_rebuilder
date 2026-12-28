import 'dart:convert';

import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

/// Made-up lines in the shapes a Claude Code transcript writes.
String line(Map<String, Object?> json) => jsonEncode(json);

String user(Object content, {bool meta = false}) => line({
  'type': 'user',
  if (meta) 'isMeta': true,
  'message': {'role': 'user', 'content': content},
});

String assistant(List<Map<String, Object?>> blocks) => line({
  'type': 'assistant',
  'message': {'role': 'assistant', 'content': blocks},
});

void expectKept(String jsonLine, Speaker speaker, String text) {
  final read = TranscriptLine.read(jsonLine);
  expect(read, isA<KeptLine>());
  read as KeptLine; // cast-ok: checked by the expect above
  expect(read.speaker, speaker);
  expect(read.text, text);
}

void expectDropped(String jsonLine) =>
    expect(TranscriptLine.read(jsonLine), isA<DroppedLine>());

void main() {
  group('keeps', () {
    test('text a person typed', () {
      expectKept(user('a harbour'), Speaker.person, 'a harbour');
    });

    test('the time a line was written', () {
      final read = TranscriptLine.read(
        line({
          'type': 'user',
          'timestamp': '2026-12-23T08:15:00.000Z',
          'message': {'content': 'a harbour'},
        }),
      );
      expect(
        read,
        isA<KeptLine>().having(
          (k) => k.at,
          'at',
          DateTime.utc(2026, 12, 23, 8, 15),
        ),
      );
    });

    test('a person line made of text blocks', () {
      expectKept(
        user([
          {'type': 'text', 'text': 'one'},
          {'type': 'text', 'text': 'two'},
        ]),
        Speaker.person,
        'one\n\ntwo',
      );
    });

    test('only the text blocks of an assistant reply', () {
      expectKept(
        assistant([
          {'type': 'thinking', 'thinking': 'secret'},
          {'type': 'text', 'text': 'shown'},
          {'type': 'tool_use', 'name': 'Bash', 'input': <String, Object?>{}},
        ]),
        Speaker.claude,
        'shown',
      );
    });
  });

  group('drops', () {
    final dropped = {
      'a person line that is a wrapper': user('<command-name>x</command-name>'),
      'a wrapper after leading space': user('  \n<system-reminder>x'),
      'a person line with a tool result': user([
        {'type': 'tool_result', 'content': 'memory index'},
      ]),
      'a person line mixing text and a tool result': user([
        {'type': 'text', 'text': 'hi'},
        {'type': 'tool_result', 'content': 'dump'},
      ]),
      'a person line with a wrapper block': user([
        {'type': 'text', 'text': 'hi'},
        {'type': 'text', 'text': '<hook>x</hook>'},
      ]),
      'a meta line': user('injected', meta: true),
      'an assistant line with only a tool call': assistant([
        {'type': 'tool_use', 'name': 'Read', 'input': <String, Object?>{}},
      ]),
      'an assistant line with only thinking': assistant([
        {'type': 'thinking', 'thinking': 'x'},
      ]),
      'a system line': line({'type': 'system', 'content': 'hook output'}),
      'an attachment': line({'type': 'attachment', 'attachment': 'x'}),
      'a request blob with text': line({
        'type': 'api-request-blob',
        'message': {
          'content': [
            {'type': 'text', 'text': 'x'},
          ],
        },
      }),
      'a sidechain line': line({
        'type': 'user',
        'isSidechain': true,
        'message': {'content': 'from a subagent'},
      }),
      'a line of an unknown type': line({
        'type': 'something-new',
        'message': {'content': 'x'},
      }),
      'an unknown block type': assistant([
        {'type': 'something-new', 'text': 'x'},
      ]),
      'a blank text block': assistant([
        {'type': 'text', 'text': '  '},
      ]),
      'a line that is not JSON': '{not json',
      'a line that is a JSON list': '[1, 2]',
    };
    for (final MapEntry(:key, :value) in dropped.entries) {
      test(key, () => expectDropped(value));
    }
  });
}
