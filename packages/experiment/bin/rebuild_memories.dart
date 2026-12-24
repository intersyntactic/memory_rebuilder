import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';

/// Rebuilds one memory per imported passage, in both renderings.
///
/// Usage: `rebuild_memories <data folder> <model>`
///
/// The data folder must be outside the repo and hold an import. Every
/// memory is stamped with the model that ran, its session and the repo's
/// commit, so the code must be committed first: a commit for edited code
/// would name code that didn't run.
Future<void> main(List<String> args) async {
  if (args.length != 2) _fail('usage: rebuild_memories <data> <model>');
  final repo = OutsideRepoPath.repoRoot();
  final data =
      DataLayout.parse(args[0], repoRoot: repo) ??
      _fail('${args[0]} is inside the repo');
  final commit = switch (committedHead(repo)) {
    (commit: final c?, why: _) => c,
    (commit: null, :final why) => _fail(why),
  };
  final passages = LogbookFolder(data.logbook)
      .passages(importedIds(data.importedIds.readAsStringSync()));
  if (passages.isEmpty) _fail('no passages in the logbook');

  final rendered = await Future.wait([
    for (final (i, p) in passages.indexed)
      _rebuild(p, data.rebuildInstances, i, args[1], commit),
  ]);
  data.memories.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'memories': [for (final r in rendered) r.toJson()],
    }),
  );
  stdout.writeln('${rendered.length} memories written to ${data.root}');
}

Future<MemoryRenderings> _rebuild(
  StoredPassage passage,
  Directory scratch,
  int index,
  String model,
  GitCommit commit,
) async {
  final home = Directory('${scratch.path}/$index/home')
    ..createSync(recursive: true);
  final work = Directory('${scratch.path}/$index/work')
    ..createSync(recursive: true);
  final claude = IsolatedClaude(home: home, work: work, model: model);
  for (var attempt = 1; attempt <= _attempts; attempt++) {
    final turn = await claude.ask(
      rebuildPrompt(passage.body, partner: 'Nick'),
      systemPrompt: rebuildSystemPrompt,
      recordReads: false,
    );
    final json = JsonObject.decode(_stripFence(turn.text));
    final ran = ModelName.parse(turn.model);
    final session = SessionId.parse(turn.sessionId);
    if (ran == null || session == null) {
      _fail('passage $index: unreadable model or session from claude');
    }
    final memory = RebuiltMemory.rebuilt(
      firstPersonText: json.string('firstPerson'),
      sources: SourceEntries.of(passage.id),
      rebuiltBy: RebuiltBy.of(model: ran, session: session, rebuilder: commit),
    );
    final rendered = memory == null
        ? null
        : MemoryRenderings.of(
            moment: passage.moment,
            memory: memory,
            labelledNote: json.string('labelledNote'),
          );
    if (rendered != null) return rendered;
    final word = MemoryRenderings.firstPersonWord(json.string('labelledNote'));
    stderr.writeln(
      'passage $index attempt $attempt refused (${word ?? 'blank'}); '
      'trying again',
    );
  }
  _fail('no acceptable memory for passage $index in $_attempts attempts');
}

const _attempts = 3;

/// The JSON inside a ```json fence, or the text as it is.
String _stripFence(String text) {
  final fenced = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(text);
  return (fenced?.group(1) ?? text).trim();
}

Never _fail(String why) {
  stderr.writeln(why);
  exit(1);
}
