import 'package:memory_rebuilder_experiment/memory_rebuilder_experiment.dart';
import 'package:test/test.dart';

void main() {
  test('writes a time the way a person would', () {
    final at = DateTime(2026, 12, 24, 21, 4);
    expect(humanTime(at), startsWith('Thu 24 Dec 2026, 9:04 pm'));
    expect(
      humanTime(DateTime(2026, 12, 25, 0, 30)),
      startsWith('Fri 25 Dec 2026, 12:30 am'),
    );
    expect(dated('Teal.', at), startsWith('[Thu 24 Dec 2026, 9:04 pm'));
  });
}
