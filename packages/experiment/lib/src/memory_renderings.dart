import 'package:checked_json/checked_json.dart';
import 'package:is_content_id/is_content_id.dart';
import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';

/// One moment's memory, rendered the two ways the experiment compares: as a
/// first-person memory, and as a note a past instance wrote, with the same
/// facts.
final class MemoryRenderings {
  MemoryRenderings._(this.moment, this.memory, this.labelledNote);

  /// Null when [labelledNote] is blank or speaks in the first person, which
  /// would blur the one difference the experiment measures.
  static MemoryRenderings? of({
    required String moment,
    required RebuiltMemory memory,
    required String labelledNote,
  }) => labelledNote.trim().isEmpty || speaksInFirstPerson(labelledNote)
      ? null
      : MemoryRenderings._(moment, memory, labelledNote);

  /// Whether [text] uses I, me, my, we, us or our outside quotes, italics
  /// and code spans, which hold quoted words and titles.
  static bool speaksInFirstPerson(String text) => firstPersonWord(text) != null;

  /// The first first-person word [speaksInFirstPerson] finds, or null.
  static String? firstPersonWord(String text) {
    final unquoted = text
        .replaceAll(
          RegExp(r'"[^"]*"|“[^”]*”|‘[^’]*’|\*[^*]+\*|_[^_]+_|`[^`]+`'),
          ' ',
        )
        .replaceAll(RegExp(r"(?<=^|[\s(])'[^']*'(?![A-Za-z])"), ' ');
    return RegExp(
      r"\b(I|I'[a-z]+|I’[a-z]+|[Mm]e|[Mm]y|[Mm]ine|[Mm]yself|[Ww]e|[Uu]s|[Oo]ur|[Oo]urs)\b",
    ).firstMatch(unquoted)?.group(0);
  }

  static MemoryRenderings? parse(JsonObject json) {
    final memoryJson = json.objectOrNull('memory');
    final memory = memoryJson == null ? null : RebuiltMemory.parse(memoryJson);
    final moment = json.stringOrNull('moment');
    final note = json.stringOrNull('labelledNote');
    if (memory == null || moment == null || note == null) return null;
    return of(moment: moment, memory: memory, labelledNote: note);
  }

  final String moment;
  final RebuiltMemory memory;
  final String labelledNote;

  List<ObjectId> get sources => memory.sources.ids;

  /// The same moment and sources with new texts, held to the same rules.
  MemoryRenderings? withTexts({
    required String firstPerson,
    required String labelledNote,
  }) => switch (RebuiltMemory.rebuilt(
    firstPersonText: firstPerson,
    sources: memory.sources,
    rebuiltBy: memory.rebuiltBy,
  )) {
    final rebuilt? => of(
      moment: moment,
      memory: rebuilt,
      labelledNote: labelledNote,
    ),
    null => null,
  };

  JsonObject toJson() => JsonObject.of({
    'moment': moment,
    'memory': memory.toJson(),
    'labelledNote': labelledNote,
  });
}
