import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../demo.dart';
import 'adb.dart';
import 'fs_utils.dart';
import 'layout.dart';

class AppInfo {
  AppInfo({
    required this.package,
    required this.apkPath,
    required this.versionCode,
    required this.system,
    this.appSize,
    this.dataSize,
    this.cacheSize,
  });

  final String package;
  final String apkPath;
  final int? versionCode;
  final bool system;
  int? appSize;
  int? dataSize;
  int? cacheSize;

  int? get totalSize =>
      appSize == null ? null : appSize! + (dataSize ?? 0) + (cacheSize ?? 0);
}

class AppService {
  AppService(this.serial);
  final String serial;
  final _adb = Adb.instance;

  Future<List<AppInfo>> list({bool includeSystem = false}) async {
    if (Demo.enabled) return Demo.apps();
    final user = _parseList(
        await _adb.shell(serial, 'pm list packages -3 -f --show-versioncode'), false);
    final apps = <AppInfo>[...user];
    if (includeSystem) {
      apps.addAll(_parseList(
          await _adb.shell(serial, 'pm list packages -s -f --show-versioncode'), true));
    }
    try {
      await _fillSizes(apps);
    } catch (_) {}
    apps.sort((a, b) => (b.totalSize ?? 0).compareTo(a.totalSize ?? 0));
    return apps;
  }

  List<AppInfo> _parseList(String out, bool system) {
    final result = <AppInfo>[];
    for (var line in out.split('\n')) {
      line = line.trim();
      if (!line.startsWith('package:')) continue;
      line = line.substring(8);
      int? vc;
      final vm = RegExp(r' versionCode:(\d+)$').firstMatch(line);
      if (vm != null) {
        vc = int.tryParse(vm.group(1)!);
        line = line.substring(0, vm.start);
      }
      final eq = line.lastIndexOf('=');
      if (eq < 0) continue;
      result.add(AppInfo(
        package: line.substring(eq + 1),
        apkPath: line.substring(0, eq),
        versionCode: vc,
        system: system,
      ));
    }
    return result;
  }

  Future<void> _fillSizes(List<AppInfo> apps) async {
    final out = await _adb.shell(serial, 'dumpsys diskstats');
    List<dynamic>? arr(String key) {
      final m = RegExp('^$key: (\\[.*\\])\$', multiLine: true).firstMatch(out);
      if (m == null) return null;
      try {
        return jsonDecode(m.group(1)!) as List<dynamic>;
      } catch (_) {
        return null;
      }
    }

    final names = arr('Package Names');
    final app = arr('App Sizes');
    final data = arr('App Data Sizes');
    final cache = arr('Cache Sizes');
    if (names == null || app == null) return;
    final idx = <String, int>{for (var i = 0; i < names.length; i++) names[i] as String: i};
    for (final a in apps) {
      final i = idx[a.package];
      if (i == null) continue;
      a.appSize = (app[i] as num).toInt();
      if (data != null && i < data.length) a.dataSize = (data[i] as num).toInt();
      if (cache != null && i < cache.length) a.cacheSize = (cache[i] as num).toInt();
    }
  }

  /// Copies all APK files (base + splits) of [app] into
  /// `<deviceRoot>/Uygulamalar/<package>/` (folder names per [Layout]).
  /// Skips if the same version exists.
  Future<bool> backup(AppInfo app, String deviceRoot,
      {void Function(Process)? onProcess}) async {
    final layout = await Layout.forBackup(deviceRoot);
    final dir = Directory(p.join(layout.appsDir(deviceRoot), safeName(app.package)));
    final infoFile = File(p.join(dir.path, layout.appInfoFile));
    if (await infoFile.exists()) {
      try {
        final info = jsonDecode(await infoFile.readAsString()) as Map<String, dynamic>;
        if (info['versionCode'] == app.versionCode && app.versionCode != null) return true;
      } catch (_) {}
    }
    final paths = (await _adb.shell(serial, 'pm path ${app.package}'))
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.startsWith('package:'))
        .map((l) => l.substring(8))
        .toList();
    if (paths.isEmpty) return false;
    final tmp = Directory('${dir.path}.part');
    if (await tmp.exists()) await tmp.delete(recursive: true);
    await tmp.create(recursive: true);
    final files = <String>[];
    for (final src in paths) {
      // The path comes from the phone: keep only a safe file name inside tmp.
      final name = safeName(p.posix.basename(src));
      if (!p.isWithin(tmp.path, p.join(tmp.path, name))) continue;
      final proc = await _adb.start(['pull', src, p.join(tmp.path, name)], serial: serial);
      onProcess?.call(proc);
      proc.stderr.drain<void>();
      await proc.stdout.drain<void>();
      if (await proc.exitCode != 0) {
        await tmp.delete(recursive: true);
        return false;
      }
      files.add(name);
    }
    await File(p.join(tmp.path, layout.appInfoFile)).writeAsString(
        const JsonEncoder.withIndent('  ').convert({
      'package': app.package,
      'versionCode': app.versionCode,
      'files': files,
      'backupDate': DateTime.now().toIso8601String(),
      'restore': files.length > 1
          ? 'adb install-multiple ${files.join(' ')}'
          : 'adb install ${files.first}',
    }));
    if (await dir.exists()) await dir.delete(recursive: true);
    await tmp.rename(dir.path);
    return true;
  }
}
