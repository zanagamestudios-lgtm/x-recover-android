import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../l10n.dart';

import 'adb.dart';
import 'layout.dart';

/// Sends backed-up media and APKs back to the phone.
class RestoreService {
  RestoreService(this.serial, {required this.log});
  final String serial;
  final void Function(String) log;
  final _adb = Adb.instance;
  bool cancelled = false;
  Process? _proc;

  static const remoteBase = '/sdcard/Pictures/X Recover';

  void cancel() {
    cancelled = true;
    _proc?.kill();
  }

  /// Pushes each album folder to `/sdcard/Pictures/X Recover/<album>/` and
  /// asks MediaStore to index them so they show up in the Gallery.
  Future<int> pushAlbums(List<String> albumDirs, void Function(int done, int total) onProgress) async {
    var done = 0;
    final total = albumDirs.length;
    for (final dir in albumDirs) {
      if (cancelled) break;
      final name = p.basename(dir);
      log(t('“{name}” gönderiliyor…', {'name': name}));
      // Pushing a folder into an existing remote folder creates <remote>/<name>.
      await _adb.run(['shell', 'mkdir', '-p', '"$remoteBase"'], serial: serial);
      final proc = await _adb.start(['push', '--sync', dir, '$remoteBase/'], serial: serial);
      _proc = proc;
      final err = StringBuffer();
      proc.stderr.transform(const Utf8Decoder(allowMalformed: true)).listen(err.write);
      final out = StringBuffer();
      proc.stdout.transform(const Utf8Decoder(allowMalformed: true)).listen(out.write);
      final code = await proc.exitCode;
      _proc = null;
      if (code != 0) {
        if (!cancelled) log(t('Hata: {name} — {err}', {'name': name, 'err': err.toString().trim()}));
      } else {
        final summary = out.toString().trim().split('\n').where((l) => l.contains('pushed')).lastOrNull;
        log(summary != null
            ? t('“{name}” tamam ({summary}).', {'name': name, 'summary': summary.trim()})
            : t('“{name}” tamam.', {'name': name}));
      }
      done++;
      onProgress(done, total);
    }
    await scanMedia();
    return done;
  }

  Future<void> scanMedia() async {
    log(t('Galeri yenileniyor…'));
    // Android 11+: rescan the primary volume; older: per-folder broadcast.
    final r = await _adb.run(
        ['shell', 'content', 'call', '--method', 'scan_volume', '--uri', 'content://media', '--arg', 'external_primary'],
        serial: serial);
    if (r.exitCode != 0 || (r.stdout as String).contains('Exception')) {
      await _adb.run([
        'shell',
        'am',
        'broadcast',
        '-a',
        'android.intent.action.MEDIA_SCANNER_SCAN_FILE',
        '-d',
        'file://${Uri.encodeFull(remoteBase)}',
      ], serial: serial);
    }
  }

  /// Installs a backed-up app folder (base.apk + splits) with `adb install(-multiple)`.
  Future<bool> installApp(String appDir) async {
    final infoFile = Layout.appInfoIn(appDir);
    if (infoFile == null) return false;
    final info = jsonDecode(await infoFile.readAsString()) as Map<String, dynamic>;
    final files = (info['files'] as List).cast<String>().map((f) => p.join(appDir, f)).toList();
    log(t('{pkg} yükleniyor…', {'pkg': info['package']}));
    final args = files.length > 1 ? ['install-multiple', '-r', ...files] : ['install', '-r', files.first];
    final r = await _adb.run(args, serial: serial);
    final out = '${r.stdout}${r.stderr}'.trim();
    final ok = r.exitCode == 0 && out.contains('Success');
    log(ok
        ? t('{pkg} yüklendi.', {'pkg': info['package']})
        : t('Hata: {name} — {err}', {'name': info['package'], 'err': out.split('\n').last}));
    return ok;
  }
}
