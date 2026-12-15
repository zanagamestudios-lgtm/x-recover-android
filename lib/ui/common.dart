import 'dart:io';

import '../app_state.dart';
import '../l10n.dart';
import '../services/platform.dart';

Future<void> pickBackupRoot() async {
  final state = AppState.instance;
  final dir = await pickFolder(title: t('Yedeklerin kaydedileceği klasörü seçin'));
  if (dir != null) await state.setBackupRoot(dir);
}

/// Opens a folder in Explorer, creating it first if needed.
Future<void> openFolder(String path) async {
  await Directory(path).create(recursive: true);
  await openPath(path);
}

/// Opens a file with its default app (or a folder in Explorer) without creating it.
Future<void> openPath(String path) async {
  if (Platform.isWindows) {
    await Process.run('explorer.exe', [path]);
  } else if (Platform.isMacOS) {
    await Process.run('open', [path]);
  }
}
