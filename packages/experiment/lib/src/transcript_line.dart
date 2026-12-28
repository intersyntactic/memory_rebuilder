import 'package:checked_json/checked_json.dart';

/// Who said a kept line of a transcript.
enum Speaker {
  /// The person at the keyboard.
  person,

  /// The assistant.
  claude,
}

/// A line of a Claude Code transcript, sorted by the import rule: only text
/// a person typed and the text blocks of the assistant's replies are kept.
/// Everything else, including any line this doesn't recognise, is dropped,
/// so a new kind of line can't leak in.
sealed class TranscriptLine {
  const TranscriptLine();

  /// Sorts one jsonl line.
  static TranscriptLine read(String jsonLine) {
    final JsonObject json;
    try {
      json = JsonObject.decode(jsonLine);
    } on FormatException {
      return const DroppedLine();
    }
    if (json.booleanOrNull('isMeta') ?? false) return const DroppedLine();
    if (json.booleanOrNull('isSidechain') ?? false) return const DroppedLine();
    final at = switch (json.stringOrNull('timestamp')) {
      final t? => DateTime.tryParse(t),
      null => null,
    };
    final message = json.objectOrNull('message');
    if (message == null) return const DroppedLine();
    final content = message.valueOrNull('content');
    if (content == null) return const DroppedLine();
    return switch (_LineType.parse(json.stringOrNull('type'))) {
      _LineType.user => _typed(content, at),
      _LineType.assistant => _replied(content, at),
      null => const DroppedLine(),
    };
  }

  /// A person's line is kept only when all of it is text and none of that
  /// text is a wrapper (it starts with `<`). A tool result anywhere in it
  /// drops the whole line.
  static TranscriptLine _typed(JsonValue content, DateTime? at) {
    final texts = switch (content) {
      JsonString(:final value) => [value],
      JsonList() => _allTextBlocks(content),
      JsonObject() || JsonNumber() || JsonBoolean() || JsonNull() => null,
    };
    if (texts == null || texts.isEmpty) return const DroppedLine();
    if (texts.any((t) => t.trimLeft().startsWith('<'))) {
      return const DroppedLine();
    }
    return KeptLine(Speaker.person, texts.join('\n\n'), at);
  }

  /// An assistant's line keeps its text blocks; thinking and tool calls are
  /// left out.
  static TranscriptLine _replied(JsonValue content, DateTime? at) {
    if (content is! JsonList) return const DroppedLine();
    final texts = [for (final block in content) ?_textOf(block)];
    if (texts.isEmpty) return const DroppedLine();
    return KeptLine(Speaker.claude, texts.join('\n\n'), at);
  }

  /// The text of every block, or null if any block isn't text.
  static List<String>? _allTextBlocks(JsonList blocks) {
    final texts = <String>[];
    for (final block in blocks) {
      final text = _textOf(block);
      if (text == null) return null;
      texts.add(text);
    }
    return texts;
  }

  static String? _textOf(JsonValue block) {
    if (block is! JsonObject) return null;
    if (_BlockType.parse(block.stringOrNull('type')) != _BlockType.text) {
      return null;
    }
    final text = block.stringOrNull('text');
    return text == null || text.trim().isEmpty ? null : text;
  }
}

/// A line the import keeps.
final class KeptLine extends TranscriptLine {
  const KeptLine(this.speaker, this.text, [this.at]);

  final Speaker speaker;
  final String text;

  /// When the line was written, if the transcript says.
  final DateTime? at;
}

/// A line the import leaves out.
final class DroppedLine extends TranscriptLine {
  const DroppedLine();
}

/// The only line types the import may keep anything from.
enum _LineType {
  user,
  assistant;

  static _LineType? parse(String? wire) =>
      values.where((t) => t.name == wire).firstOrNull;
}

/// The only content block type the import keeps.
enum _BlockType {
  text;

  static _BlockType? parse(String? wire) =>
      values.where((t) => t.name == wire).firstOrNull;
}
