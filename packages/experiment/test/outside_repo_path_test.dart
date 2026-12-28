import 'dart:io';

import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

void main() {
  late Directory base;
  late Directory repo;

  setUp(() {
    base = Directory.systemTemp.createTempSync('outside_repo_path_test');
    repo = Directory('${base.path}/repo')..createSync();
    Directory('${repo.path}/data').createSync();
    Link('${base.path}/sneaky').createSync(repo.path);
  });

  tearDown(() => base.deleteSync(recursive: true));

  OutsideRepoPath? parse(String p) => OutsideRepoPath.parse(p, repoRoot: repo);

  test('takes a path beside the repo', () {
    expect(parse('${base.path}/memory-data/run.json'), isNotNull);
  });

  test('takes a sibling whose name starts with the repo name', () {
    expect(parse('${base.path}/repo-data/run.json'), isNotNull);
  });

  final refused = {
    'the repo itself': '/repo',
    'its git-ignored data folder': '/repo/data/run.json',
    'a file not yet made inside it': '/repo/new/deep/run.json',
    'a climb back in': '/memory-data/../repo/x.json',
    'a symlink that leads into it': '/sneaky/x.json',
  };
  for (final MapEntry(:key, :value) in refused.entries) {
    test('refuses $key', () => expect(parse('${base.path}$value'), isNull));
  }
}
