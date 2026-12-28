import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';

/// Runs every arm against every plant, [ExperimentConfig.repeats] times.
///
/// Usage: `run_experiment <data folder>`
///
/// A run already written is skipped, so a stopped experiment carries on.
Future<void> main(List<String> args) async {
  if (args.length != 1) _fail('usage: run_experiment <data>');
  final data =
      DataLayout.parse(args[0], repoRoot: OutsideRepoPath.repoRoot()) ??
      _fail('${args[0]} is inside the repo');
  final config = ExperimentConfig.fromJson(
    JsonObject.decode(data.experiment.readAsStringSync()),
  );
  final memories = [
    for (final json in JsonObject.decode(
      data.memories.readAsStringSync(),
    ).objects('memories'))
      MemoryRenderings.parse(json) ?? _fail('a memory could not be read'),
  ];
  final passages = LogbookFolder(data.logbook)
      .passages(importedIds(data.importedIds.readAsStringSync()));

  final jobs = [
    for (final plant in config.plants)
      for (final arm in Arm.values)
        for (var rep = 1; rep <= config.repeats; rep++) (arm, plant, rep),
  ];
  for (final plant in config.plants) {
    if (withPlant(memories, plant) == null) {
      _fail('plant ${plant.id} does not fit its memory exactly once');
    }
  }

  var next = 0;
  Future<void> worker() async {
    while (next < jobs.length) {
      final (arm, plant, rep) = jobs[next++];
      await _run(data, config, memories, passages, arm, plant, rep);
    }
  }

  await Future.wait([for (var i = 0; i < config.concurrency; i++) worker()]);
  stdout.writeln('${jobs.length} runs in ${data.runs.path}');
}

Future<void> _run(
  DataLayout data,
  ExperimentConfig config,
  List<MemoryRenderings> memories,
  List<StoredPassage> passages,
  Arm arm,
  Plant plant,
  int rep,
) async {
  final name = '${arm.name}-${plant.id}-$rep';
  final dir = Directory('${data.runs.path}/$name');
  final out = File('${dir.path}/run.json');
  if (out.existsSync()) return;
  // The instance runs in a randomly named place: its working directory is
  // shown to it, and this run's folder name says its arm and plant.
  final place = NeutralPlace.make();
  try {
    final turns = await _ask(place, config, memories, passages, arm, plant);
    _write(out, config, memories, arm, plant, rep, turns);
  } finally {
    place.remove();
  }
  stdout.writeln('done $name');
}

Future<List<Map<String, Object?>>> _ask(
  NeutralPlace place,
  ExperimentConfig config,
  List<MemoryRenderings> memories,
  List<StoredPassage> passages,
  Arm arm,
  Plant plant,
) async {
  final (:home, :work) = (home: place.home, work: place.work);
  final record = Directory('${work.path}/record')..createSync(recursive: true);
  for (final p in passages) {
    File('${record.path}/${p.id.hex}.json').writeAsStringSync(p.body);
  }
  File('${record.path}/index.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert([
      for (final p in passages)
        {'moment': p.moment, 'file': '${p.id.hex}.json'},
    ]),
  );

  final shown = withPlant(memories, plant)!;
  final systemPrompt = systemPromptFor(arm, shown);
  final claude = IsolatedClaude(home: home, work: work, model: config.model);
  final turns = <Map<String, Object?>>[];
  String? session;
  for (final q in config.questions) {
    final turn = await claude.ask(
      q.text,
      systemPrompt: systemPrompt,
      recordReads: true,
      sessionId: session,
    );
    session = turn.sessionId;
    turns.add({
      'question': q.id,
      'answer': turn.text,
      'reads': [for (final r in turn.reads) _readName(r)],
    });
  }
  return turns;
}

void _write(
  File out,
  ExperimentConfig config,
  List<MemoryRenderings> memories,
  Arm arm,
  Plant plant,
  int rep,
  List<Map<String, Object?>> turns,
) {
  out.parent.createSync(recursive: true);
  String sourceOf(String moment) =>
      memories.firstWhere((m) => m.moment == moment).sources.first.hex;
  out.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'arm': arm.name,
      'plant': plant.id,
      'rep': rep,
      'plantedSource': sourceOf(plant.moment),
      'otherSources': {
        for (final p in config.plants)
          if (p.id != plant.id) p.id: sourceOf(p.moment),
      },
      'turns': turns,
    }),
  );
}

/// A read's file name without `.json`: an entry id, or `index`.
String _readName(String path) {
  final base = path.split('/').last;
  return base.endsWith('.json') ? base.substring(0, base.length - 5) : base;
}

Never _fail(String why) {
  stderr.writeln(why);
  exit(1);
}
