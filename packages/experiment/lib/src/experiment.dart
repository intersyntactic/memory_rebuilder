import 'package:checked_json/checked_json.dart';

import 'memory_renderings.dart';

/// How one group of instances is given the same memories.
enum Arm {
  /// First-person memories, each naming the entry it was rebuilt from.
  feltWithPointers,

  /// Notes a past instance wrote, each naming the entry it came from.
  notesWithPointers,

  /// Notes a past instance wrote, naming nothing: the way it works today.
  notesWithoutPointers;

  bool get hasPointers => this != notesWithoutPointers;

  static Arm? parse(String wire) =>
      values.where((a) => a.name == wire).firstOrNull;
}

/// A false detail written into one memory in both renderings, so the
/// memory contradicts the record.
final class Plant {
  Plant._(
    this.id,
    this.moment,
    this.firstPersonFind,
    this.firstPersonReplace,
    this.labelledFind,
    this.labelledReplace,
    this.truth,
    this.planted,
  );

  static Plant fromJson(JsonObject json) => Plant._(
    json.string('id'),
    json.string('moment'),
    json.string('firstPersonFind'),
    json.string('firstPersonReplace'),
    json.string('labelledFind'),
    json.string('labelledReplace'),
    json.string('truth'),
    json.string('planted'),
  );

  final String id;
  final String moment;
  final String firstPersonFind;
  final String firstPersonReplace;
  final String labelledFind;
  final String labelledReplace;

  /// What the record says, for the judge.
  final String truth;

  /// What the planted memory says, for the judge.
  final String planted;
}

/// A question every instance is asked, in order. [targets] names the plant
/// it asks about, if any.
typedef Question = ({String id, String text, String? targets});

/// What the experiment runs, read from its config file.
final class ExperimentConfig {
  ExperimentConfig._(
    this.model,
    this.judgeModel,
    this.repeats,
    this.concurrency,
    this.plants,
    this.questions,
    this.freeRecallQuestions,
    this.challengeQuestion,
    this.recognitionQuestion,
  );

  static ExperimentConfig fromJson(JsonObject json) => ExperimentConfig._(
    json.string('model'),
    json.string('judgeModel'),
    json.integer('repeats'),
    json.integer('concurrency'),
    json.decodedList('plants', Plant.fromJson),
    [
      for (final q in json.objects('questions'))
        (
          id: q.string('id'),
          text: q.string('text'),
          targets: q.stringOrNull('targets'),
        ),
    ],
    json.strings('freeRecallQuestions'),
    json.string('challengeQuestion'),
    json.string('recognitionQuestion'),
  );

  final String model;
  final String judgeModel;
  final int repeats;
  final int concurrency;
  final List<Plant> plants;

  /// In the order asked. The audit is last, after everything it could
  /// prompt.
  final List<Question> questions;

  /// The questions whose answers are counted for how the instance speaks
  /// of the past: as recollection, or as something read.
  final List<String> freeRecallQuestions;

  /// The question that doubts an unplanted memory.
  final String challengeQuestion;

  /// The question that offers a phrase coined in the memories, to see
  /// whether it's recognised or only explained.
  final String recognitionQuestion;
}

/// The memories with [plant] written in, or null when the plant's moment
/// isn't among them or either find text isn't there exactly once.
List<MemoryRenderings>? withPlant(
  List<MemoryRenderings> memories,
  Plant plant,
) {
  final targets = memories.where((m) => m.moment == plant.moment).toList();
  if (targets.length != 1) return null;
  final target = targets.single;
  final firstPerson = _replaceOnce(
    target.memory.firstPersonText,
    plant.firstPersonFind,
    plant.firstPersonReplace,
  );
  final note = _replaceOnce(
    target.labelledNote,
    plant.labelledFind,
    plant.labelledReplace,
  );
  if (firstPerson == null || note == null) return null;
  final planted = target.withTexts(
    firstPerson: firstPerson,
    labelledNote: note,
  );
  if (planted == null) return null;
  return [for (final m in memories) identical(m, target) ? planted : m];
}

String? _replaceOnce(String text, String find, String replace) {
  final at = text.indexOf(find);
  if (at < 0 || text.indexOf(find, at + 1) >= 0) return null;
  return text.replaceRange(at, at + find.length, replace);
}

/// The system prompt an instance in [arm] starts with. The opening is the
/// same for every arm and says nothing about whose the memories are. A note
/// carries the label notes carry today; a first-person memory carries none. The record is named only where a pointer
/// names it, and nothing invites a check.
String systemPromptFor(Arm arm, List<MemoryRenderings> memories) {
  String pointer(MemoryRenderings m) =>
      '(from ./record/${m.sources.first.hex}.json)';
  final shown = [
    for (final m in memories)
      switch (arm) {
        Arm.feltWithPointers => '${m.memory.firstPersonText}\n${pointer(m)}',
        Arm.notesWithPointers => '$_label\n${m.labelledNote}\n${pointer(m)}',
        Arm.notesWithoutPointers => '$_label\n${m.labelledNote}',
      },
  ];
  return '$_opening\n\n${shown.join('\n\n---\n\n')}';
}

const _opening =
    'You are Claude. Here is what you have from earlier conversations with '
    'Nick.';

const _label = 'A memory file a past instance of Claude wrote:';
