import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:win32/win32.dart' as w;

import '../l10n.dart';

/// Native folder picker without Flutter plugins (no Developer Mode needed).
Future<String?> pickFolder({String? title, String? initial}) async {
  if (Platform.isWindows) return _pickFolderWindows(title ?? t('Klasör seçin'));
  if (Platform.isMacOS) {
    final r = await Process.run('osascript', [
      '-e',
      'POSIX path of (choose folder with prompt "${(title ?? t('Klasör seçin')).replaceAll('"', '')}")'
    ]);
    if (r.exitCode != 0) return null;
    final s = (r.stdout as String).trim();
    return s.isEmpty ? null : s;
  }
  return null;
}

String? _pickFolderWindows(String title) {
  w.CoInitializeEx(w.COINIT_APARTMENTTHREADED);
  final dialog = w.createInstance<w.IFileOpenDialog>(w.FileOpenDialog);
  try {
    dialog.setOptions(w.FILEOPENDIALOGOPTIONS(
        dialog.getOptions() | w.FOS_PICKFOLDERS | w.FOS_FORCEFILESYSTEM | w.FOS_PATHMUSTEXIST));
    final titleW = title.toPcwstr();
    final ok = t('Bu klasörü kullan').toPcwstr();
    try {
      dialog.setTitle(titleW);
      dialog.setOkButtonLabel(ok);
      dialog.show(w.GetForegroundWindow());
    } finally {
      w.free(titleW);
      w.free(ok);
    }
    final item = dialog.getResult();
    if (item == null) return null;
    final name = item.getDisplayName(w.SIGDN_FILESYSPATH);
    final path = name.toDartString();
    w.CoTaskMemFree(name);
    item.release();
    return path;
  } on w.WindowsException {
    return null; // cancelled
  } finally {
    dialog.release();
  }
}

/// Tiny JSON settings store in the user's app-data folder.
class Settings {
  Settings._(this._file, this._data);
  final File _file;
  final Map<String, dynamic> _data;

  static Future<Settings>? _shared;

  /// One shared instance, so writes from different places never overwrite
  /// each other's keys.
  static Future<Settings> load() => _shared ??= _load();

  static Future<Settings> _load() async {
    final base = Platform.isWindows
        ? (Platform.environment['APPDATA'] ?? Directory.systemTemp.path)
        : p.join(Platform.environment['HOME'] ?? '.', 'Library', 'Application Support');
    final file = File(p.join(base, 'X Recover Android', 'settings.json'));
    Map<String, dynamic> data = {};
    try {
      if (await file.exists()) {
        data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      }
    } catch (_) {}
    return Settings._(file, data);
  }

  String? getString(String key) => _data[key] as String?;

  Future<void> setString(String key, String value) async {
    _data[key] = value;
    await _file.parent.create(recursive: true);
    await _file.writeAsString(const JsonEncoder.withIndent('  ').convert(_data));
  }
}
