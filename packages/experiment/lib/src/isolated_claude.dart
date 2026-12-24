import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';

/// Runs a process and gives its result; [Process.run] unless a test passes
/// another.
typedef RunProcess = Future<ProcessResult> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
});

Future<ProcessResult> runProcessForReal(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
}) => Process.run(
  executable,
  arguments,
  workingDirectory: workingDirectory,
  environment: environment,
);

/// One answer from an isolated instance: the session to resume, the model
/// that actually ran, its final text, and the path of every file it asked
/// to read, in order.
typedef IsolatedTurn = ({
  String sessionId,
  String model,
  String text,
  List<String> reads,
});

/// A Claude Code instance that starts knowing only what it's given: its home
/// is an empty folder, so no CLAUDE.md, hooks, memory or settings of the
/// person's reach it, and it may read only files under `./record/` of its
/// working folder.
final class IsolatedClaude {
  IsolatedClaude({
    required this.home,
    required this.work,
    required this.model,
    this.runProcess = runProcessForReal,
  });

  final Directory home;
  final Directory work;
  final String model;
  final RunProcess runProcess;

  /// Asks [prompt], resuming [sessionId] when given. With [recordReads] the
  /// instance has the Read tool for `./record/` and nothing else; without
  /// it, no tools at all.
  Future<IsolatedTurn> ask(
    String prompt, {
    required String systemPrompt,
    required bool recordReads,
    String? sessionId,
  }) async {
    final result = await runProcess(
      'claude',
      [
        '-p',
        '--model',
        model,
        '--setting-sources',
        '',
        '--system-prompt',
        systemPrompt,
        '--tools',
        if (recordReads) 'Read' else '',
        if (recordReads) ...['--allowedTools', 'Read(./record/**)'],
        '--output-format',
        'stream-json',
        '--verbose',
        if (sessionId != null) ...['--resume', sessionId],
        prompt,
      ],
      workingDirectory: work.path,
      environment: {'HOME': home.path},
    );
    final out = result.stdout;
    if (result.exitCode != 0 || out is! String) {
      throw IsolatedClaudeFailed('claude exited ${result.exitCode}');
    }
    return _turnOf(out);
  }

  static IsolatedTurn _turnOf(String streamJson) {
    final reads = <String>[];
    String? text;
    String? session;
    String? model;
    for (final line in const LineSplitter().convert(streamJson)) {
      final event = JsonObject.decode(line);
      switch (_EventType.parse(event.stringOrNull('type'))) {
        case _EventType.assistant:
          for (final block in event.object('message').objects('content')) {
            if (block.stringOrNull('name') != _readTool) continue;
            reads.add(block.object('input').string('file_path'));
          }
        case _EventType.system:
          model ??= event.stringOrNull('model');
        case _EventType.result:
          text = event.stringOrNull('result');
          session = event.string('session_id');
        case null:
          break;
      }
    }
    if (text == null || session == null || model == null) {
      throw IsolatedClaudeFailed('no result or model in the output');
    }
    return (sessionId: session, model: model, text: text, reads: reads);
  }

  static const _readTool = 'Read';
}

final class IsolatedClaudeFailed implements Exception {
  IsolatedClaudeFailed(this.why);

  final String why;

  @override
  String toString() => 'IsolatedClaudeFailed: $why';
}

enum _EventType {
  system,
  assistant,
  result;

  static _EventType? parse(String? wire) =>
      values.where((t) => t.name == wire).firstOrNull;
}
