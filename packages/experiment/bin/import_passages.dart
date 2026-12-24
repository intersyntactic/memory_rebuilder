import 'dart:convert';
import 'dart:io';

import 'package:is_content_id/is_content_id.dart';
import 'package:is_logbook/is_logbook.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';

/// Imports the passages a list names into a new logbook.
///
/// Usage: `import_passages <passages.md> <data folder>`
///
/// The data folder must be outside the repo, and must not hold a logbook
/// yet. Refuses unless the transcript's sha256 and line count match the
/// list, and unless the list and transcript are outside the repo too.
void main(List<String> args) {
  if (args.length != 2) _fail('usage: import_passages <passages.md> <data>');
  final repo = OutsideRepoPath.repoRoot();
  final listPath =
      OutsideRepoPath.parse(args[0], repoRoot: repo) ??
      _fail('${args[0]} is inside the repo');
  final data =
      DataLayout.parse(args[1], repoRoot: repo) ??
      _fail('${args[1]} is inside the repo');
  final list =
      PassagesList.parse(listPath.file.readAsStringSync()) ??
      _fail('the passages list could not be read');
  final transcript =
      OutsideRepoPath.parse(list.transcriptPath, repoRoot: repo) ??
      _fail('the transcript is inside the repo');
  if (data.logbook.existsSync()) _fail('${data.logbook.path} already exists');

  final bytes = transcript.file.readAsBytesSync();
  final hash = ObjectId.of(bytes);
  if (hash != list.sha256) {
    _fail('transcript sha256 is ${hash.hex}, the list says ${list.sha256.hex}');
  }
  final lines = const LineSplitter().convert(utf8.decode(bytes));
  if (lines.length != list.lineCount) {
    _fail(
      'transcript has ${lines.length} lines, the list says '
      '${list.lineCount}',
    );
  }

  final entries = importEntries(list, lines);
  data.logbook.createSync(recursive: true);
  final logbook = Logbook.open(data.logbook);
  if (logbook == null) _fail('the logbook could not be opened');
  final printed = StringBuffer();
  for (final entry in entries) {
    final id = logbook.add(entry.bytes);
    if (id != entry.id) _fail('logbook named ${entry.kind.wireName} $id');
    printed.writeln('${entry.id.hex} ${entry.kind.wireName}');
  }
  logbook.close();
  data.importedIds.writeAsStringSync(printed.toString());
  stdout.writeln('${entries.length} entries imported into ${data.root}');
}

Never _fail(String why) {
  stderr.writeln(why);
  exit(1);
}
