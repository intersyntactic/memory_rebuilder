import 'dart:convert';
import 'dart:io';

import 'package:is_content_id/is_content_id.dart';
import 'package:is_logbook/is_logbook.dart';
import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';

/// Imports the passages a list names into a new logbook.
///
/// Usage: `import_passages <passages.md> <new logbook folder>`
///
/// Refuses unless the transcript's sha256 and line count match the list, and
/// unless the logbook folder doesn't exist yet. Prints each entry's id.
void main(List<String> args) {
  if (args.length != 2) _fail('usage: import_passages <passages.md> <folder>');
  final list = PassagesList.parse(File(args[0]).readAsStringSync());
  if (list == null) _fail('the passages list could not be read');
  final folder = Directory(args[1]);
  if (folder.existsSync()) _fail('${folder.path} already exists');

  final bytes = File(list.transcriptPath).readAsBytesSync();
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
  folder.createSync(recursive: true);
  final logbook = Logbook.open(folder);
  if (logbook == null) _fail('the logbook could not be opened');
  for (final entry in entries) {
    final id = logbook.add(entry.bytes);
    if (id != entry.id) _fail('logbook named ${entry.kind.wireName} $id');
    stdout.writeln('${entry.id.hex} ${entry.kind.wireName}');
  }
  logbook.close();
}

Never _fail(String why) {
  stderr.writeln(why);
  exit(1);
}
