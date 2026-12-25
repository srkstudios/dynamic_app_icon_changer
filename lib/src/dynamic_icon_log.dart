import 'package:flutter/foundation.dart';

/// How important a [DynamicIconLog] is.
enum DynamicIconLogLevel {
  /// The call did what was asked.
  info,

  /// The call succeeded but had no effect, e.g. on a blacklisted device.
  warning,

  /// The call failed. The same failure is thrown as a `DynamicIconException`.
  error,
}

/// Receives log entries. See `DynamicAppIconChanger.onLog`.
typedef DynamicIconLogger = void Function(DynamicIconLog entry);

/// One log entry about a call made through `DynamicAppIconChanger`.
@immutable
class DynamicIconLog {
  /// Creates a log entry.
  const DynamicIconLog({
    required this.level,
    required this.title,
    required this.platform,
    required this.time,
    this.message,
    this.code,
    this.fix,
  });

  final DynamicIconLogLevel level;

  /// Short summary, e.g. `Icon changed`.
  final String title;

  /// More detail, e.g. `Default → IconBlue`.
  final String? message;

  /// Error code, e.g. `ICON_NOT_FOUND`. Only set for errors.
  final String? code;

  /// How to solve the problem, when known.
  final String? fix;

  /// Platform name, e.g. `Android`.
  final String platform;

  final DateTime time;

  /// Single-line form, suited to other loggers.
  @override
  String toString() => [
    '[DynamicAppIcon] ${level.name.toUpperCase()}: $title',
    if (code != null) '($code)',
    if (message != null) '- $message',
    if (fix != null) 'Fix: $fix',
  ].join(' ');

  /// Multi-line boxed form, suited to consoles. [color] adds ANSI colour codes
  /// by level.
  String toBox({bool color = false}) {
    const width = 60;
    const name = '┌─ Dynamic App Icon ';
    final label = ' ${level.name.toUpperCase()}';
    final clock = [
      time.hour,
      time.minute,
      time.second,
    ].map((n) => n.toString().padLeft(2, '0')).join(':');
    final (emoji, tint) = switch (level) {
      DynamicIconLogLevel.info => ('✅', '32'),
      DynamicIconLogLevel.warning => ('⚠️', '33'),
      DynamicIconLogLevel.error => ('❌', '31'),
    };
    // Each line resets its own colour: consoles print them one by one.
    String paint(String text, String codes) =>
        color ? '\x1B[${codes}m$text\x1B[0m' : text;

    return [
      paint(name + '─' * (width - name.length - label.length) + label, tint),
      for (final (text, style) in [
        ('$emoji $title', '1;$tint'),
        if (code != null) (code!, tint),
        if (message != null) (message!, tint),
        if (fix != null) ('🔧 Fix: $fix', tint),
        ('$platform · $clock', '2;$tint'),
      ])
        for (final line in _wrap(text, width - 2))
          '${paint('│', tint)} ${paint(line, style)}',
      paint('└${'─' * (width - 1)}', tint),
    ].join('\n');
  }

  static Iterable<String> _wrap(String text, int width) sync* {
    for (final paragraph in text.trim().split('\n')) {
      var line = '';
      for (final word in paragraph.split(' ')) {
        if (line.isNotEmpty && line.length + 1 + word.length > width) {
          yield line;
          line = word;
        } else {
          line = line.isEmpty ? word : '$line $word';
        }
      }
      yield line;
    }
  }
}

/// Ready-made loggers for `DynamicAppIconChanger.onLog`.
abstract final class DynamicIconLogs {
  /// Prints each entry to the console in a box, coloured by level on Android,
  /// Windows and Linux.
  static void boxed(DynamicIconLog entry) => debugPrint(
    entry.toBox(
      color:
          !kIsWeb &&
          const {
            TargetPlatform.android,
            TargetPlatform.windows,
            TargetPlatform.linux,
          }.contains(defaultTargetPlatform),
    ),
  );

  /// Same box as [boxed], never coloured.
  static void plain(DynamicIconLog entry) => debugPrint(entry.toBox());
}
