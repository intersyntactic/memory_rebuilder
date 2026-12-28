import 'dart:io';

/// A home and a working folder for one instance, under a randomly named
/// temporary folder. Claude Code shows an instance its working directory,
/// so a path naming the experiment or the arm would tell it what it's in.
final class NeutralPlace {
  NeutralPlace._(this._root, this.home, this.work);

  /// A new place, made by [makeTemp], which makes a randomly named folder.
  factory NeutralPlace.make({
    Directory Function() makeTemp = makeRandomTempFolder,
  }) {
    final root = makeTemp();
    return NeutralPlace._(
      root,
      Directory('${root.path}/h')..createSync(),
      Directory('${root.path}/w')..createSync(),
    );
  }

  final Directory _root;
  final Directory home;
  final Directory work;

  /// Deletes the place and everything an instance left in it.
  void remove() => _root.deleteSync(recursive: true);
}

/// A new folder in the system temp folder, named only by random characters.
Directory makeRandomTempFolder() => Directory.systemTemp.createTempSync('t');
