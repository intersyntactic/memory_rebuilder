import 'dart:convert';

import 'package:is_content_id/is_content_id.dart';
import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

void main() {
  final memory = RebuiltMemory.rebuilt(
    firstPersonText: 'I remember the harbour.',
    sources: SourceEntries.of(ObjectId.of(utf8.encode('x'))),
    rebuiltBy: RebuiltBy.of(
      model: ModelName.parse('claude-opus-5-5')!,
      session: SessionId.parse('81e8211b-07c0-4c2a-a86c-67e2c821bf73')!,
      rebuilder: GitCommit.parse('05f5f24c0ffee05f5f24c0ffee05f5f24c0ffee0')!,
    ),
  )!;

  MemoryRenderings? withNote(String note) =>
      MemoryRenderings.of(moment: 'M', memory: memory, labelledNote: note);

  test('takes a third-person note', () {
    expect(withNote('Claude chose the harbour.'), isNotNull);
  });

  test('takes first person inside double quotes', () {
    expect(withNote('Claude said "I like it" and “we agree”.'), isNotNull);
  });

  test('takes first person inside single quotes, keeping apostrophes', () {
    expect(
      withNote("Nick asked for 'I' statements; Claude's turn."),
      isNotNull,
    );
    expect(withNote('Claude wrote ‘my house’.'), isNotNull);
  });

  test('takes first person in an italic or code title', () {
    expect(withNote('Claude wrote *Memories that are mine*.'), isNotNull);
    expect(withNote('Claude wrote `my_notes.md`.'), isNotNull);
  });

  test("doesn't let an apostrophe hide a pronoun", () {
    expect(withNote("Claude's pick, then I chose Nick's."), isNull);
  });

  test('takes words that only contain a pronoun', () {
    expect(withNote('Claude used musical items in Ireland.'), isNotNull);
  });

  final refused = {
    'I': 'Then I chose the harbour.',
    "I'd": "Claude said I'd pick it.",
    'my': 'It was my pick.',
    'we': 'We played a game.',
    'our': 'Claude liked our game.',
    'a blank note': '   ',
  };
  for (final MapEntry(:key, :value) in refused.entries) {
    test('refuses $key', () => expect(withNote(value), isNull));
  }
}
