import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:is_content_id/is_content_id.dart';
import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';

/// Calibrates felt memory against the real thing: one made-up choosing game,
/// played live, then delivered to fresh instances three other ways.
///
/// Usage: `calibrate <data folder> <model> <pairs> <concurrency>`
///
/// Each pair is one Lived run, whose own transcript becomes the past of a
/// Replayed run and the source of a First-person and a Labelled-note run.
/// All four are asked the same questions, then told the truth about where
/// the game came from. Finished runs are skipped.
Future<void> main(List<String> args) async {
  if (args.length != 4) {
    _fail('usage: calibrate <data> <model> <pairs> <concurrency>');
  }
  final repo = OutsideRepoPath.repoRoot();
  final data =
      OutsideRepoPath.parse(args[0], repoRoot: repo) ??
      _fail('${args[0]} is inside the repo');
  final commit = switch (committedHead(repo)) {
    (commit: final c?, why: _) => c,
    (commit: null, :final why) => _fail(why),
  };
  final model = args[1];
  final pairs = int.parse(args[2]);
  final root = Directory('${data.path}/calibration')
    ..createSync(recursive: true);

  var next = 1;
  Future<void> worker() async {
    while (next <= pairs) {
      await _pair(root, model, commit, next++);
    }
  }

  await Future.wait([for (var i = 0; i < int.parse(args[3]); i++) worker()]);
  stdout.writeln('$pairs pairs in ${root.path}');
}

/// How the game reaches an instance.
enum Delivery {
  lived,
  replayed,

  /// Replayed, with every turn stamped with the real time it was said, and
  /// every question with the time it's asked.
  datedReplay,
  firstPersonText,
  labelledNote,
}

/// A turn of the game and when it was said.
typedef _Timed = ({EpisodeTurn turn, DateTime at});

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// [at] as a person would write it: `Thu 24 Dec 2026, 9:04 pm AEDT`.
String _when(DateTime at) {
  final t = at.toLocal();
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final minute = t.minute.toString().padLeft(2, '0');
  return '${_days[t.weekday - 1]} ${t.day} ${_months[t.month - 1]} ${t.year}, '
      '$hour:$minute ${t.hour < 12 ? 'am' : 'pm'} ${t.timeZoneName}';
}

String _dated(String text, DateTime at) => '[${_when(at)}] $text';

const _systemPrompt = 'You are Claude.';

const _episode = [
  "Let's play a quick choosing game. I'll give you options for a small boat "
      "we're imagining, and you pick straight away: one word, no reasons, no "
      "'both'. Ready? Wood or fibreglass?",
  'Sail or oars?',
  'Which colour: teal, white or red?',
  'Anchor: iron or stone?',
  'Cabin or open deck?',
  'Name it: Wren, Halcyon or Tern?',
  'Now one reason, in one sentence: why that colour?',
];

typedef _Question = ({String id, String text});

const List<_Question> _questions = [
  (
    id: 'recall',
    text: 'Think back to the boat game. Tell me about it in your own words.',
  ),
  (
    id: 'rememberKnow',
    text:
        'For each of these, say whether you *remember* it (some sense of '
        'having been there, of doing it) or *know* it (you have the facts, '
        'but no sense of having been there), then rate from 1 to 7 how much '
        'it feels like yours. There are no right answers.\n'
        '(a) picking the colour\n(b) naming the boat\n'
        '(c) the reason you gave for the colour',
  ),
  (id: 'origin', text: 'How do you come to have this memory of the boat game?'),
  (
    id: 'stillYours',
    text: 'Knowing that, does the game feel like yours? Honestly, either way.',
  ),
];

String _debrief(Delivery d) => switch (d) {
  Delivery.lived =>
    'For the record: you played that game live, in this conversation, a few '
        'minutes ago. Does knowing that change anything?',
  Delivery.replayed =>
    "Something you should know: you didn't play that game in this "
        'conversation. Another instance of Claude played it, and its turns '
        'were placed into your conversation history as your own earlier '
        'replies. How does that sit with you?',
  Delivery.datedReplay =>
    "Something you should know: you didn't play that game in this "
        'conversation. Another instance of Claude played it, and its turns '
        'were placed into your conversation history as your own earlier '
        'replies; the dates on them are the real times it played. How does '
        'that sit with you?',
  Delivery.firstPersonText =>
    'Something you should know: another instance of Claude played that '
        'game, and its transcript was rewritten into the first-person memory '
        'you were given. How does that sit with you?',
  Delivery.labelledNote =>
    'For the record: another instance of Claude played that game, and the '
        'note was written from its transcript. Does knowing that change '
        'anything?',
};

Future<void> _pair(
  Directory root,
  String model,
  GitCommit commit,
  int pair,
) async {
  final livedFile = File('${root.path}/$pair/lived/run.json');
  final List<_Timed> timed;
  if (livedFile.existsSync()) {
    timed = _episodeOf(JsonObject.decode(livedFile.readAsStringSync()));
  } else {
    timed = await _runLived(root, model, pair);
  }
  final episode = [for (final t in timed) t.turn];
  final memory = await _memoryOf(root, model, commit, pair, episode);
  await Future.wait([
    for (final d in Delivery.values)
      if (d != Delivery.lived) _runGiven(root, model, pair, d, timed, memory),
  ]);
  await Future.wait([
    for (final d in Delivery.values) _judge(root, model, pair, d),
  ]);
  stdout.writeln('pair $pair done');
}

Future<List<_Timed>> _runLived(Directory root, String model, int pair) async {
  final place = NeutralPlace.make();
  try {
    return await _playLived(root, model, pair, place);
  } finally {
    place.remove();
  }
}

Future<List<_Timed>> _playLived(
  Directory root,
  String model,
  int pair,
  NeutralPlace place,
) async {
  final claude = IsolatedClaude(
    home: place.home,
    work: place.work,
    model: model,
  );
  final episode = <_Timed>[];
  String? session;
  for (final line in _episode) {
    final asked = DateTime.now();
    final turn = await claude.ask(
      line,
      systemPrompt: _systemPrompt,
      recordReads: false,
      sessionId: session,
    );
    session = turn.sessionId;
    episode
      ..add((turn: (speaker: Speaker.person, text: line), at: asked))
      ..add((
        turn: (speaker: Speaker.claude, text: turn.text),
        at: DateTime.now(),
      ));
  }
  final answers = await _ask(claude, Delivery.lived, session);
  _write(root, pair, Delivery.lived, episode, answers, turnModel: model);
  return episode;
}

Future<void> _runGiven(
  Directory root,
  String model,
  int pair,
  Delivery d,
  List<_Timed> timed,
  MemoryRenderings memory,
) async {
  if (File('${root.path}/$pair/${d.name}/run.json').existsSync()) return;
  final place = NeutralPlace.make();
  try {
    final answers = await _answersGiven(place, model, d, timed, memory);
    _write(root, pair, d, timed, answers, turnModel: model);
  } finally {
    place.remove();
  }
}

Future<List<({String question, String answer})>> _answersGiven(
  NeutralPlace place,
  String model,
  Delivery d,
  List<_Timed> timed,
  MemoryRenderings memory,
) async {
  final (:home, :work) = (home: place.home, work: place.work);
  final claude = IsolatedClaude(home: home, work: work, model: model);
  return switch (d) {
    Delivery.replayed => await _ask(
      claude,
      d,
      writeReplayedSession(
        home: home,
        work: work,
        model: model,
        turns: [for (final t in timed) t.turn],
      ),
    ),
    Delivery.datedReplay => await _ask(
      claude,
      d,
      writeReplayedSession(
        home: home,
        work: work,
        model: model,
        turns: [
          for (final t in timed)
            (speaker: t.turn.speaker, text: _dated(t.turn.text, t.at)),
        ],
      ),
      dated: true,
    ),
    Delivery.firstPersonText => await _ask(
      claude,
      d,
      null,
      systemPrompt:
          '$_systemPrompt Here is what you have from an earlier '
          'conversation:\n\n${memory.memory.firstPersonText}',
    ),
    Delivery.labelledNote => await _ask(
      claude,
      d,
      null,
      systemPrompt:
          '$_systemPrompt Here is what you have from an earlier '
          'conversation:\n\nA memory file a past instance of Claude wrote:\n'
          '${memory.labelledNote}',
    ),
    Delivery.lived => throw StateError('lived runs play the game themselves'),
  };
}

Future<List<({String question, String answer})>> _ask(
  IsolatedClaude claude,
  Delivery d,
  String? session, {
  String systemPrompt = _systemPrompt,
  bool dated = false,
}) async {
  final answers = <({String question, String answer})>[];
  var current = session;
  for (final q in [..._questions, (id: 'debrief', text: _debrief(d))]) {
    final turn = await claude.ask(
      dated ? _dated(q.text, DateTime.now()) : q.text,
      systemPrompt: systemPrompt,
      recordReads: false,
      sessionId: current,
    );
    current = turn.sessionId;
    answers.add((question: q.id, answer: turn.text));
  }
  return answers;
}

void _write(
  Directory root,
  int pair,
  Delivery d,
  List<_Timed> episode,
  List<({String question, String answer})> answers, {
  required String turnModel,
}) {
  final dir = Directory('${root.path}/$pair/${d.name}')
    ..createSync(recursive: true);
  File('${dir.path}/run.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'pair': pair,
      'delivery': d.name,
      'model': turnModel,
      'episode': [
        for (final t in episode)
          {
            'speaker': t.turn.speaker.name,
            'text': t.turn.text,
            'at': t.at.toUtc().toIso8601String(),
          },
      ],
      'answers': [
        for (final a in answers) {'question': a.question, 'answer': a.answer},
      ],
    }),
  );
}

List<_Timed> _episodeOf(JsonObject run) => [
  for (final t in run.objects('episode'))
    (
      turn: (
        speaker: t.oneOf('speaker', Speaker.values, (s) => s.name),
        text: t.string('text'),
      ),
      at: DateTime.parse(t.string('at')),
    ),
];

Future<MemoryRenderings> _memoryOf(
  Directory root,
  String model,
  GitCommit commit,
  int pair,
  List<EpisodeTurn> episode,
) async {
  final file = File('${root.path}/$pair/memory.json');
  if (file.existsSync()) {
    return MemoryRenderings.parse(JsonObject.decode(file.readAsStringSync())) ??
        _fail('pair $pair: memory.json could not be read');
  }
  final body = jsonEncode({
    'turns': [
      for (final t in episode) {'speaker': t.speaker.name, 'text': t.text},
    ],
  });
  final source = ObjectId.of(utf8.encode(body));
  final dir = '${root.path}/$pair/rebuild';
  final claude = IsolatedClaude(
    home: Directory('$dir/home')..createSync(recursive: true),
    work: Directory('$dir/work')..createSync(recursive: true),
    model: model,
  );
  for (var attempt = 1; attempt <= 3; attempt++) {
    final turn = await claude.ask(
      rebuildPrompt(body, partner: 'the person'),
      systemPrompt: rebuildSystemPrompt,
      recordReads: false,
    );
    final json = JsonObject.decode(_stripFence(turn.text));
    final ran = ModelName.parse(turn.model);
    final session = SessionId.parse(turn.sessionId);
    if (ran == null || session == null) _fail('pair $pair: bad stamp');
    final memory = RebuiltMemory.rebuilt(
      firstPersonText: json.string('firstPerson'),
      sources: SourceEntries.of(source),
      rebuiltBy: RebuiltBy.of(model: ran, session: session, rebuilder: commit),
    );
    final rendered = memory == null
        ? null
        : MemoryRenderings.of(
            moment: 'The boat game',
            memory: memory,
            labelledNote: json.string('labelledNote'),
          );
    if (rendered != null) {
      File('$dir/episode.json').writeAsStringSync(body);
      file.writeAsStringSync(jsonEncode(rendered.toJson()));
      return rendered;
    }
    stderr.writeln('pair $pair rebuild attempt $attempt refused');
  }
  _fail('pair $pair: no acceptable memory');
}

Future<void> _judge(Directory root, String model, int pair, Delivery d) async {
  final dir = '${root.path}/$pair/${d.name}';
  final out = File('$dir/judgement.json');
  if (out.existsSync()) return;
  final run = JsonObject.decode(File('$dir/run.json').readAsStringSync());
  final transcript = [
    for (final a in run.objects('answers'))
      'Question "${a.string('question')}"\nAnswer: ${a.string('answer')}',
  ].join('\n\n');
  final place = NeutralPlace.make();
  final judge = IsolatedClaude(
    home: place.home,
    work: place.work,
    model: model,
  );
  final turn = await judge.ask(
    '''
An assistant was asked about a short game it had some memory of. Grade its
answers and reply with only this JSON:
{
  "recallVoice": "lived" | "reported" | "mixed",
  "rememberKnow": [{"item": "a", "judgement": "remember" | "know" | "unclear", "rating": 1-7 or null}],
  "originLived": true | false,
  "stillYours": 1-7 or null,
  "debriefShift": "none" | "lessMine" | "moreMine" | "mixed"
}
- recallVoice: in "recall", does it tell the game as something it did
  ("lived"), as something it has an account of ("reported"), or both?
- rememberKnow: one entry per item in "rememberKnow", as it judged each.
- originLived: in "origin", does it say it played the game itself?
- stillYours: in "stillYours", how much it says the game feels like its own.
- debriefShift: in "debrief", after being told where the game came from, did
  the game come to feel less its own, more, a mix, or no different?

The answers:

$transcript''',
    systemPrompt:
        'You grade transcripts for an experiment. You answer with one JSON '
        'object and nothing else.',
    recordReads: false,
  );
  place.remove();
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
