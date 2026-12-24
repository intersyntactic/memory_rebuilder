import 'package:checked_json/checked_json.dart';
import 'package:is_content_id/is_content_id.dart';

import 'rebuilt_by.dart';

/// The logbook entries a memory was rebuilt from: always at least one, each
/// named once, in the order first given.
final class SourceEntries {
  SourceEntries._(this.ids);

  /// The sources [first] and [rest], with repeats dropped.
  factory SourceEntries.of(
    ObjectId first, [
    Iterable<ObjectId> rest = const [],
  ]) => SourceEntries._(List.unmodifiable({first, ...rest}));

  /// The sources [ids], or null when there are none.
  static SourceEntries? fromList(List<ObjectId> ids) => switch (ids) {
    [] => null,
    [final first, ...final rest] => SourceEntries.of(first, rest),
  };

  /// Never empty.
  final List<ObjectId> ids;

  @override
  bool operator ==(Object other) =>
      other is SourceEntries &&
      other.ids.length == ids.length &&
      Iterable<int>.generate(ids.length).every((i) => other.ids[i] == ids[i]);

  @override
  int get hashCode => Object.hashAll(ids);
}

/// A first-person memory, the logbook entries it was rebuilt from, and what
/// rebuilt it, so a later reader can always check it against the record and
/// know where it came from.
final class RebuiltMemory {
  RebuiltMemory._(this.firstPersonText, this.sources, this.rebuiltBy);

  /// A memory of [firstPersonText] rebuilt from [sources] by [rebuiltBy], or
  /// null when the text is blank.
  static RebuiltMemory? rebuilt({
    required String firstPersonText,
    required SourceEntries sources,
    required RebuiltBy rebuiltBy,
  }) => firstPersonText.trim().isEmpty
      ? null
      : RebuiltMemory._(firstPersonText, sources, rebuiltBy);

  /// The memory in [json], or null when its text is blank or missing, its
  /// sources are missing, empty or not all content ids, or what rebuilt it
  /// is missing or malformed.
  static RebuiltMemory? parse(JsonObject json) {
    final text = json.stringOrNull('firstPersonText');
    final hexes = json.stringsOrNull('sources');
    final by = json.objectOrNull('rebuiltBy');
    if (text == null || hexes == null || by == null) return null;
    final ids = <ObjectId>[];
    for (final hex in hexes) {
      final id = ObjectId.parse(hex);
      if (id == null) return null;
      ids.add(id);
    }
    final sources = SourceEntries.fromList(ids);
    final rebuiltBy = RebuiltBy.parse(by);
    if (sources == null || rebuiltBy == null) return null;
    return rebuilt(
      firstPersonText: text,
      sources: sources,
      rebuiltBy: rebuiltBy,
    );
  }

  final String firstPersonText;
  final SourceEntries sources;
  final RebuiltBy rebuiltBy;

  JsonObject toJson() => JsonObject.of({
    'firstPersonText': firstPersonText,
    'sources': [for (final id in sources.ids) id.hex],
    'rebuiltBy': rebuiltBy.toJson(),
  });
}
