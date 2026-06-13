import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warn, error }

class Logger {
  static void log(LogLevel level, String tag, String message, [Object? error, StackTrace? stack]) {
    final ts = DateTime.now().toIso8601String();
    final prefix = switch (level) {
      LogLevel.debug => 'D',
      LogLevel.info => 'I',
      LogLevel.warn => 'W',
      LogLevel.error => 'E',
    };
    final line = '[$ts][$prefix][$tag] $message';
    if (level == LogLevel.error) {
      debugPrint('$line${error != null ? ' | $error' : ''}');
      if (stack != null) debugPrint(stack.toString());
    } else {
      debugPrint(line);
    }
  }

  static void d(String tag, String msg) => log(LogLevel.debug, tag, msg);
  static void i(String tag, String msg) => log(LogLevel.info, tag, msg);
  static void w(String tag, String msg) => log(LogLevel.warn, tag, msg);
  static void e(String tag, String msg, [Object? err, StackTrace? st]) => log(LogLevel.error, tag, msg, err, st);
}
