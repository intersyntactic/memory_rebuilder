import 'package:checked_json/checked_json.dart';

/// The name of a model as its API reports it, like `claude-opus-5-5`.
final class ModelName {
  ModelName._(this.value);

  /// Null unless [s] is lower-case letters, digits, `.`, `-` and `_`,
  /// starting with a letter.
  static ModelName? parse(String s) =>
      _shape.hasMatch(s) ? ModelName._(s) : null;

  static final _shape = RegExp(r'^[a-z][a-z0-9._-]*$');

  final String value;

  @override
  bool operator ==(Object other) => other is ModelName && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// The id of the Claude Code session a memory was rebuilt in.
final class SessionId {
  SessionId._(this.value);

  /// Null unless [s] is a lower-case UUID.
  static SessionId? parse(String s) =>
      _shape.hasMatch(s) ? SessionId._(s) : null;

  static final _shape = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  final String value;

  @override
  bool operator ==(Object other) => other is SessionId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// A git commit, by its full 40-character sha.
final class GitCommit {
  GitCommit._(this.sha);

  /// Null unless [s] is 40 lower-case hex digits.
  static GitCommit? parse(String s) =>
      _shape.hasMatch(s) ? GitCommit._(s) : null;

  static final _shape = RegExp(r'^[0-9a-f]{40}$');

  final String sha;

  @override
  bool operator ==(Object other) => other is GitCommit && other.sha == sha;

  @override
  int get hashCode => sha.hashCode;

  @override
  String toString() => sha;
}

/// What rebuilt a memory: the model that ran, the session it ran in, and the
/// commit of the rebuilder's code.
final class RebuiltBy {
  RebuiltBy._(this.model, this.session, this.rebuilder);

  factory RebuiltBy.of({
    required ModelName model,
    required SessionId session,
    required GitCommit rebuilder,
  }) => RebuiltBy._(model, session, rebuilder);

  /// Null when any field is missing or malformed.
  static RebuiltBy? parse(JsonObject json) {
    final model = json.stringOrNull('model');
    final session = json.stringOrNull('session');
    final rebuilder = json.stringOrNull('rebuilder');
    if (model == null || session == null || rebuilder == null) return null;
    return switch ((
      ModelName.parse(model),
      SessionId.parse(session),
      GitCommit.parse(rebuilder),
    )) {
      (final m?, final s?, final r?) => RebuiltBy._(m, s, r),
      _ => null,
    };
  }

  final ModelName model;
  final SessionId session;
  final GitCommit rebuilder;

  JsonObject toJson() => JsonObject.of({
    'model': model.value,
    'session': session.value,
    'rebuilder': rebuilder.sha,
  });
}
