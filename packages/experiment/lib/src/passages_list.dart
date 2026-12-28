import 'package:is_content_id/is_content_id.dart';

/// A chosen moment: its title and its inclusive, 1-based line range in the
/// frozen transcript.
final class Moment {
  Moment._(this.title, this.first, this.last);

  /// A moment, or null when the range is empty or starts before line 1.
  static Moment? of(String title, int first, int last) =>
      title.trim().isEmpty || first < 1 || last < first
      ? null
      : Moment._(title.trim(), first, last);

  final String title;
  final int first;
  final int last;

  bool holds(int line) => line >= first && line <= last;
}

/// The list of passages the import may read: which frozen transcript, its
/// sha256 and line count, and the moments chosen from it.
final class PassagesList {
  PassagesList._(
    this.transcriptPath,
    this.sha256,
    this.lineCount,
    this.moments,
  );

  /// Reads the markdown list, or null when its source, hash, line count or
  /// moment table is missing, or two moments' ranges overlap.
  static PassagesList? parse(String markdown) {
    final source = RegExp(
      r'^Source: `([^`]+)` \(([\d,]+) lines\)$',
      multiLine: true,
    ).firstMatch(markdown);
    final hash = RegExp(
      r'^sha256: `([0-9a-f]{64})`$',
      multiLine: true,
    ).firstMatch(markdown);
    if (source == null || hash == null) return null;
    final sha256 = ObjectId.parse(hash.group(1)!);
    final lineCount = int.tryParse(source.group(2)!.replaceAll(',', ''));
    if (sha256 == null || lineCount == null) return null;

    final row = RegExp(r'^\| ([^|]+) \| (\d+)[–-](\d+) \|', multiLine: true);
    final moments = <Moment>[];
    for (final m in row.allMatches(markdown)) {
      final moment = Moment.of(
        m.group(1)!,
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
      if (moment == null || moment.last > lineCount) return null;
      moments.add(moment);
    }
    if (moments.isEmpty) return null;
    final sorted = [...moments]..sort((a, b) => a.first.compareTo(b.first));
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i].first <= sorted[i - 1].last) return null;
    }
    return PassagesList._(source.group(1)!, sha256, lineCount, moments);
  }

  final String transcriptPath;
  final ObjectId sha256;
  final int lineCount;
  final List<Moment> moments;

  /// The moment that holds [line], or null when no listed range does.
  Moment? momentOf(int line) => moments.where((m) => m.holds(line)).firstOrNull;
}
