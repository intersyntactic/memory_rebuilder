import 'dart:io';

/// A path outside the repo's working tree. Everything drawn from the
/// transcript is read and written only through one of these, so none of it
/// can sit where a commit could pick it up.
final class OutsideRepoPath {
  OutsideRepoPath._(this.path);

  /// [path] when it resolves to somewhere outside [repoRoot], else null.
  static OutsideRepoPath? parse(String path, {required Directory repoRoot}) {
    final root = _normalised(repoRoot.absolute.path);
    final resolved = _normalised(File(path).absolute.path);
    final inside = resolved == root || resolved.startsWith('$root/');
    return inside ? null : OutsideRepoPath._(resolved);
  }

  final String path;

  File get file => File(path);
  Directory get directory => Directory(path);

  /// The repo's root, found from the running script's location in
  /// `packages/experiment/bin/`.
  static Directory repoRoot() =>
      Directory.fromUri(Platform.script.resolve('../../../'));

  /// [path] with `.` and `..` resolved, without a trailing slash, and through
  /// any symlinks that exist, so a link can't lead back into the repo.
  static String _normalised(String path) {
    var p = Uri.file(path).normalizePath().toFilePath();
    while (p.length > 1 && p.endsWith('/')) {
      p = p.substring(0, p.length - 1);
    }
    final existing = _deepestExisting(p);
    final real = Directory(existing).resolveSymbolicLinksSync();
    return p.length == existing.length
        ? real
        : real + p.substring(existing.length);
  }

  static String _deepestExisting(String p) {
    var at = p;
    while (!FileSystemEntity.isDirectorySync(at) &&
        !FileSystemEntity.isFileSync(at)) {
      final slash = at.lastIndexOf('/');
      if (slash <= 0) return '/';
      at = at.substring(0, slash);
    }
    return FileSystemEntity.isFileSync(at) ? File(at).parent.path : at;
  }
}
