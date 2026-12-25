import 'dart:convert';
import 'dart:typed_data';

import 'package:is_content_id/is_content_id.dart';

import 'passages_list.dart';
import 'transcript_line.dart';

/// The kinds of entry the import writes.
enum ImportKind {
  /// Starts the chain: which transcript, its hash and the ranges read.
  memoryRebuilderImport('memory-rebuilder-import'),

  /// One chosen moment's kept lines.
  transcriptPassage('transcript-passage');

  const ImportKind(this.wireName);

  final String wireName;
}

/// One entry as is_logbook's service writes it: `<kind>\n<previous>\n<body>`,
/// named by the sha256 of those bytes.
final class ImportedEntry {
  ImportedEntry._(this.kind, this.previous, this.body)
    : bytes = Uint8List.fromList(
        utf8.encode('${kind.wireName}\n${previous?.hex ?? '-'}\n$body'),
      );

  final ImportKind kind;
  final ObjectId? previous;
  final String body;
  final Uint8List bytes;

  late final ObjectId id = ObjectId.of(bytes);
}

/// The import rule, as recorded in the import entry.
const importRule =
    'Kept: text a person typed, unless it starts with "<", and the text '
    'blocks of assistant replies. Dropped: every other line and block.';

/// The entries for [list]: one import entry, then one per moment, chained in
/// the list's order. [transcriptLines] are the transcript's lines, 1-based
/// by position; only those inside a listed range are ever decoded.
List<ImportedEntry> importEntries(
  PassagesList list,
  List<String> transcriptLines,
) {
  final start = ImportedEntry._(
    ImportKind.memoryRebuilderImport,
    null,
    jsonEncode({
      'transcriptPath': list.transcriptPath,
      'sha256': list.sha256.hex,
      'lineCount': list.lineCount,
      'importRule': importRule,
      'moments': [
        for (final m in list.moments)
          {'title': m.title, 'first': m.first, 'last': m.last},
      ],
    }),
  );
  final entries = [start];
  for (final moment in list.moments) {
    final turns = [
      for (var n = moment.first; n <= moment.last; n++)
        if (TranscriptLine.read(transcriptLines[n - 1]) case KeptLine(
          :final speaker,
          :final text,
          :final at,
        ))
          {
            'line': n,
            'speaker': speaker.name,
            'text': text,
            if (at != null) 'at': at.toUtc().toIso8601String(),
          },
    ];
    entries.add(
      ImportedEntry._(
        ImportKind.transcriptPassage,
        entries.last.id,
        jsonEncode({
          'moment': moment.title,
          'first': moment.first,
          'last': moment.last,
          'turns': turns,
        }),
      ),
    );
  }
  return entries;
}
