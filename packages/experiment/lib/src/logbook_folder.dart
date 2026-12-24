import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:is_content_id/is_content_id.dart';

/// A passage as read back from the logbook: its entry id, its moment, and
/// the kept turns as the body holds them.
typedef StoredPassage = ({ObjectId id, String moment, String body});

/// Reads entries back from an is_logbook folder by id, checking each
/// object's bytes still hash to its name.
final class LogbookFolder {
  LogbookFolder(this.folder);

  final Directory folder;

  /// The entry's bytes, split into kind, previous and body; null when the
  /// object is missing or no longer matches its id.
  ({String kind, String previous, String body})? entry(ObjectId id) {
    final file = File(
      '${folder.path}/objects/${id.hex.substring(0, 2)}/'
      '${id.hex.substring(2)}',
    );
    if (!file.existsSync()) return null;
    final bytes = file.readAsBytesSync();
    if (ObjectId.of(bytes) != id) return null;
    final text = utf8.decode(bytes);
    final first = text.indexOf('\n');
    final second = text.indexOf('\n', first + 1);
    if (first < 0 || second < 0) return null;
    return (
      kind: text.substring(0, first),
      previous: text.substring(first + 1, second),
      body: text.substring(second + 1),
    );
  }

  /// The passages among [ids], in order, skipping the import entry.
  List<StoredPassage> passages(List<ObjectId> ids) => [
    for (final id in ids)
      if (entry(id) case (:final kind, previous: _, :final body)
          when kind == _passageKind)
        (id: id, moment: JsonObject.decode(body).string('moment'), body: body),
  ];

  static const _passageKind = 'transcript-passage';
}

/// The ids an import printed, one `<id> <kind>` per line.
List<ObjectId> importedIds(String printed) => [
  for (final line in const LineSplitter().convert(printed))
    ?ObjectId.parse(line.split(' ').first),
];
