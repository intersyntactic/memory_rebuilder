import 'dart:io';

import 'outside_repo_path.dart';

/// Where each step reads and writes inside the experiment's data folder,
/// which must be outside the repo.
final class DataLayout {
  DataLayout._(this.root);

  /// The layout under [path], or null when [path] is inside [repoRoot].
  static DataLayout? parse(String path, {required Directory repoRoot}) =>
      switch (OutsideRepoPath.parse(path, repoRoot: repoRoot)) {
        final p? => DataLayout._(p.path),
        null => null,
      };

  final String root;

  Directory get logbook => Directory('$root/logbook');
  File get importedIds => File('$root/imported-ids.txt');
  File get memories => File('$root/memories.json');
  File get experiment => File('$root/experiment.json');
  Directory get rebuildInstances => Directory('$root/rebuild-instances');
  Directory get runs => Directory('$root/runs');
}
