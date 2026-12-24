import 'dart:io';

import 'package:is_memory_rebuilder_entries/is_memory_rebuilder_entries.dart';

/// The repo's HEAD commit, or null with why when anything under
/// `packages/` differs from it: a stamp naming a commit must name the code
/// that ran.
({GitCommit? commit, String why}) committedHead(Directory repo) {
  final status = Process.runSync('git', [
    '-C',
    repo.path,
    'status',
    '--porcelain',
    '--',
    'packages',
  ]);
  final changed = status.stdout;
  if (status.exitCode != 0 || changed is! String) {
    return (commit: null, why: 'git status failed');
  }
  if (changed.trim().isNotEmpty) {
    return (commit: null, why: 'commit the code first; uncommitted:\n$changed');
  }
  final head = Process.runSync('git', ['-C', repo.path, 'rev-parse', 'HEAD']);
  final sha = head.stdout;
  if (head.exitCode != 0 || sha is! String) {
    return (commit: null, why: 'git rev-parse failed');
  }
  return switch (GitCommit.parse(sha.trim())) {
    final c? => (commit: c, why: ''),
    null => (commit: null, why: 'HEAD is not a full sha'),
  };
}
