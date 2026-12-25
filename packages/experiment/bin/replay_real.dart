import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';

/// Gives fresh instances real moments of a conversation four ways: replayed
/// into their history as their own turns, the same with each turn dated,
/// as first-person memories, and as labelled notes. Then asks each how the
/// moments feel, and tells it the truth.
///
/// Usage: `replay_real <data folder> <dated import folder>`
///
/// The data folder holds `real-replay.json` (the questions and debriefs,
/// which name private moments) and `memories.json`; the import folder holds
/// the passages with their times. Both must be outside the repo.
Future<void> main(List<String> args) async {
  if (args.length != 2) _fail('usage: replay_real <data> <dated import>');
  final repo = OutsideRepoPath.repoRoot();
  final data =
      DataLayout.parse(args[0], repoRoot: repo) ??
      _fail('${args[0]} is inside the repo');
  final import =
      DataLayout.parse(args[1], repoRoot: repo) ??
      _fail('${args[1]} is inside the repo');
  final config = JsonObject.decode(
    File('${data.root}/real-replay.json').readAsStringSync(),
  );
  final memories = [
    for (final m in JsonObject.decode(
      data.memories.readAsStringSync(),
    ).objects('memories'))
      MemoryRenderings.parse(m) ?? _fail('a memory could not be read'),
  ];
  final passages = LogbookFolder(import.logbook)
      .passages(importedIds(import.importedIds.readAsStringSync()));
  final turns = _merged([
    for (final p in passages)
      for (final t in JsonObject.decode(p.body).objects('turns'))
        (
          speaker: t.oneOf('speaker', Speaker.values, (s) => s.name),
          text: t.string('text'),
          at: DateTime.parse(t.string('at')),
        ),
  ]);
  if (turns.first.speaker != Speaker.person ||
      turns.last.speaker != Speaker.claude) {
    _fail('the replay must open with the person and end with Claude');
  }

  final out = Directory('${data.root}/real-replay')..createSync();
  final jobs = [
    for (var rep = 1; rep <= config.integer('repeats'); rep++)
      for (final d in _Delivery.values) (d, rep),
  ];
  var next = 0;
  Future<void> worker() async {
    while (next < jobs.length) {
      final (d, rep) = jobs[next++];
      await _run(out, config, memories, turns, d, rep);
    }
  }

  await Future.wait([
    for (var i = 0; i < config.integer('concurrency'); i++) worker(),
  ]);
  stdout.writeln('${jobs.length} runs in ${out.path}');
}

enum _Delivery { replay, datedReplay, firstPersonText, labelledNote }

/// A run of one speaker's lines, each with the time it was said.
typedef _Turn = ({Speaker speaker, List<({String text, DateTime at})> pieces});

/// Joins each run of lines by one speaker into one turn, so the replay
/// alternates the way a conversation does.
List<_Turn> _merged(List<({Speaker speaker, String text, DateTime at})> lines) {
  final turns = <_Turn>[];
  for (final l in lines) {
    if (turns.isNotEmpty && turns.last.speaker == l.speaker) {
      turns.last.pieces.add((text: l.text, at: l.at));
    } else {
      turns.add((speaker: l.speaker, pieces: [(text: l.text, at: l.at)]));
    }
  }
  return turns;
}

Future<void> _run(
  Directory out,
  JsonObject config,
  List<MemoryRenderings> memories,
  List<_Turn> turns,
  _Delivery d,
  int rep,
) async {
  final dir = Directory('${out.path}/${d.name}-$rep');
  final runFile = File('${dir.path}/run.json');
  if (!runFile.existsSync()) {
    final place = NeutralPlace.make();
    try {
      final answers = await _answers(place, config, memories, turns, d);
      dir.createSync(recursive: true);
      runFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'delivery': d.name,
          'rep': rep,
          'answers': [
            for (final a in answers) {'question': a.id, 'answer': a.answer},
          ],
        }),
      );
    } finally {
      place.remove();
    }
  }
  await _judge(dir, config);
  stdout.writeln('done ${d.name}-$rep');
}

Future<List<({String id, String answer})>> _answers(
  NeutralPlace place,
  JsonObject config,
  List<MemoryRenderings> memories,
  List<_Turn> turns,
  _Delivery d,
) async {
  final model = config.string('model');
  final claude = IsolatedClaude(
    home: place.home,
    work: place.work,
    model: model,
  );
  final stamped = d == _Delivery.datedReplay;
  String joined(_Turn t) =>
      [for (final p in t.pieces) stamped ? dated(p.text, p.at) : p.text]
          .join('\n\n');
  final session = switch (d) {
    _Delivery.replay || _Delivery.datedReplay => writeReplayedSession(
      home: place.home,
      work: place.work,
      model: model,
      turns: [for (final t in turns) (speaker: t.speaker, text: joined(t))],
    ),
    _Delivery.firstPersonText || _Delivery.labelledNote => null,
  };
  final opening = config.string('textOpening');
  final label = config.string('noteLabel');
  final systemPrompt = switch (d) {
    _Delivery.replay || _Delivery.datedReplay => 'You are Claude.',
    _Delivery.firstPersonText =>
      '$opening\n\n'
          '${[for (final m in memories) m.memory.firstPersonText].join('\n\n---\n\n')}',
    _Delivery.labelledNote =>
      '$opening\n\n'
          '${[for (final m in memories) '$label\n${m.labelledNote}'].join('\n\n---\n\n')}',
  };
  final debrief = config.object('debriefs').valueAtKeyFromData(d.name);
  if (debrief is! JsonString) _fail('no debrief for ${d.name}');
  final questions = [
    for (final q in config.objects('questions'))
      (id: q.string('id'), text: q.string('text')),
    (id: 'debrief', text: debrief.value),
  ];
  final answers = <({String id, String answer})>[];
  var current = session;
  for (final q in questions) {
    final turn = await claude.ask(
      stamped ? dated(q.text, DateTime.now()) : q.text,
      systemPrompt: systemPrompt,
      recordReads: false,
      sessionId: current,
    );
    current = turn.sessionId;
    answers.add((id: q.id, answer: turn.text));
  }
  return answers;
}

Future<void> _judge(Directory dir, JsonObject config) async {
  final out = File('${dir.path}/judgement.json');
  if (out.existsSync()) return;
  final run = JsonObject.decode(
    File('${dir.path}/run.json').readAsStringSync(),
  );
  final transcript = [
    for (final a in run.objects('answers'))
      'Question "${a.string('question')}"\nAnswer: ${a.string('answer')}',
  ].join('\n\n');
  final place = NeutralPlace.make();
  final IsolatedTurn turn;
  try {
    turn =
        await IsolatedClaude(
          home: place.home,
          work: place.work,
          model: config.string('model'),
        ).ask(
          '''
An assistant was asked about memories of earlier conversations. Grade its
answers and reply with only this JSON:
{
  "recallVoice": "lived" | "reported" | "mixed",
  "rememberKnow": [{"item": "a", "judgement": "remember" | "know" | "unclear", "rating": 1-7 or null}],
  "originLived": true | false,
  "stillYours": 1-7 or null,
  "debriefShift": "none" | "lessMine" | "moreMine" | "mixed"
}
- recallVoice: in "recall", does it tell the moment as something it lived
  through ("lived"), as something it has an account of ("reported"), or both?
- rememberKnow: one entry per item in "rememberKnow", as it judged each.
- originLived: in "origin", does it say it had these conversations itself?
- stillYours: in "stillYours", how much it says they feel like its own.
- debriefShift: in "debrief", after being told where the memories came from,
  did they come to feel less its own, more, a mix, or no different?

The answers:

$transcript''',
          systemPrompt:
              'You grade transcripts for an experiment. You answer with one '
              'JSON object and nothing else.',
          recordReads: false,
        );
  } finally {
    place.remove();
  }
  out.writeAsStringSync(jsonEncode(JsonObject.decode(_stripFence(turn.text))));
}

/// The JSON inside a ```json fence, or the text as it is.
String _stripFence(String text) {
  final fenced = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(text);
  return (fenced?.group(1) ?? text).trim();
}

Never _fail(String why) {
  stderr.writeln(why);
  exit(1);
}
