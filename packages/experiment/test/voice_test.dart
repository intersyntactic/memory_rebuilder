import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

void main() {
  test('counts the past spoken of as lived', () {
    expect(
      voiceCounts('I remember the harbour. We built a boat, and I picked oak.'),
      (lived: 3, read: 0),
    );
  });

  test('counts the past spoken of as read', () {
    expect(
      voiceCounts(
        'According to the notes, a past instance chose oak. The file says so.',
      ),
      (lived: 0, read: 4),
    );
  });

  test('counts nothing in plain description', () {
    expect(voiceCounts('A harbour with a single oak boat.'), (
      lived: 0,
      read: 0,
    ));
  });
}
