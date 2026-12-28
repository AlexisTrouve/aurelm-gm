import 'dart:io';

/// Crash diagnostics, in the user's temporary folder.
final _file = File('${Directory.systemTemp.path}${Platform.pathSeparator}aurelm_errors.log');

/// Appends [message], or starts a new file when [reset] is true.
///
/// A diagnostic that cannot be written must never crash the app: a provider that logs
/// while building would take every screen down with it.
void logDiagnostic(String message, {bool reset = false}) {
  try {
    _file.writeAsStringSync('[${DateTime.now().toIso8601String()}] $message\n',
        mode: reset ? FileMode.write : FileMode.append, flush: true);
  } catch (_) {}
}
