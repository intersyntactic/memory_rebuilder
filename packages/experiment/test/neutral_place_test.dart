import 'dart:io';

import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

void main() {
  test('a place names nothing but random characters, and removes itself', () {
    final place = NeutralPlace.make();
    final path = place.work.resolveSymbolicLinksSync();
    expect(
      path,
      isNot(
        matches(
          RegExp(
            'memory|rebuild|felt|note|replay|lived|calibrat|run',
            caseSensitive: false,
          ),
        ),
      ),
    );
    expect(place.home.existsSync(), isTrue);
    place.remove();
    expect(Directory(path).existsSync(), isFalse);
  });
}
