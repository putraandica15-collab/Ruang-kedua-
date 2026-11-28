import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'database/database_helper.dart';

/// Synchronous, size-bounded, never-throwing crash sink. Entries must survive
/// a hard kill, so every write is flushed immediately.
class CrashLog {
  CrashLog._(this._file);
  final File _file;
  static const int _maxBytes = 64 * 1024;

  static Future<CrashLog> open() async {
    final dir = await getDatabasesPath();
    Directory(dir).createSync(recursive: true);
    return CrashLog._(File(join(dir, 'crash.log')));
  }

  void record(String message, StackTrace? stack) {
    try {
      if (_file.existsSync() && _file.lengthSync() > _maxBytes) {
        _file.writeAsStringSync('');
      }
      _file.writeAsStringSync(
        '${DateTime.now().toIso8601String()}\n$message\n${stack ?? ''}\n\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {
      // Never let the crash sink throw: it runs inside the error handlers,
      // and throwing here would recurse into them.
    }
  }
}

/// Exactly two handlers, no zone.
void installErrorHandlers(CrashLog log) {
  // Errors inside Flutter's build/layout/paint callbacks.
  FlutterError.onError = (FlutterErrorDetails details) {
    try {
      FlutterError.presentError(details);
      log.record(details.exceptionAsString(), details.stack);
    } catch (_) {
      // Never let the error handler throw — do not "fix" this into recursion.
    }
  };

  // Uncaught async errors outside the framework's callbacks.
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    try {
      log.record(error.toString(), stack);
      if (kDebugMode) debugPrint('$error\n$stack');
    } catch (_) {
      // Never let the error handler throw — do not "fix" this into recursion.
    }
    return true; // ALWAYS true: false hands control to the embedder fallback.
  };
}

class AppDeps {
  const AppDeps(this.initialUser);

  /// Logged-in user restored before the first frame, or null for the login screen.
  final Map<String, Object?>? initialUser;
}

/// Composition root: open the DB and restore the session so frame one paints
/// the right screen instead of a spinner followed by a flip.
Future<AppDeps> bootstrap() async {
  final db = await DatabaseHelper.instance.database;
  final prefs = await SharedPreferences.getInstance();
  final id = prefs.getInt('user_id');
  Map<String, Object?>? user;
  if (id != null) {
    final rows = await db.query('users', where: 'id=?', whereArgs: [id]);
    if (rows.isNotEmpty) user = rows.first;
  }
  return AppDeps(user);
}

/// Shown instead of a blank window if bootstrap fails, so the failure is loud.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Aplikasi gagal dimulai.\n\n$message',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
}
