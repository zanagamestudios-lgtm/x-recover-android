import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../l10n.dart';

const _utf8 = Utf8Codec(allowMalformed: true);

class AdbException implements Exception {
  AdbException(this.message);
  final String message;
  @override
  String toString() => message;
}

enum DeviceState { device, unauthorized, offline, noPermissions, unknown }

class AdbDevice {
  AdbDevice(this.serial, this.state, this.model);
  final String serial;
  final DeviceState state;
  final String? model;

  @override
  bool operator ==(Object other) =>
      other is AdbDevice &&
      other.serial == serial &&
      other.state == state &&
      other.model == model;

  @override
  int get hashCode => Object.hash(serial, state, model);
}

/// Thin wrapper around the bundled `adb` executable.
class Adb {
  Adb._(this.path);

  final String path;

  static Adb? _instance;
  static Adb get instance => _instance ??= Adb._(_locate());

  bool get isBundled =>
      p.isWithin(File(Platform.resolvedExecutable).parent.path, path);

  static String _locate() {
    final exe = Platform.isWindows ? 'adb.exe' : 'adb';
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = <String>[
      p.join(exeDir, 'adb', exe),
      if (Platform.isMacOS) p.normalize(p.join(exeDir, '..', 'Resources', 'adb', exe)),
    ];
    for (final env in const ['ANDROID_HOME', 'ANDROID_SDK_ROOT']) {
      final v = Platform.environment[env];
      if (v != null && v.isNotEmpty) candidates.add(p.join(v, 'platform-tools', exe));
    }
    final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    if (home != null) {
      candidates
        ..add(p.join(home, 'Android', 'Sdk', 'platform-tools', exe))
        ..add(p.join(home, 'AppData', 'Local', 'Android', 'Sdk', 'platform-tools', exe))
        ..add(p.join(home, 'Library', 'Android', 'sdk', 'platform-tools', exe));
    }
    if (Platform.isMacOS) {
      candidates
        ..add('/opt/homebrew/bin/adb')
        ..add('/usr/local/bin/adb');
    }
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return exe; // fall back to PATH
  }

  List<String> _args(List<String> args, String? serial) =>
      [if (serial != null) ...['-s', serial], ...args];

  Future<ProcessResult> run(List<String> args, {String? serial}) async {
    try {
      return await Process.run(path, _args(args, serial),
          stdoutEncoding: _utf8, stderrEncoding: _utf8);
    } on ProcessException catch (e) {
      throw AdbException(t('adb çalıştırılamadı: {e}', {'e': e.message}));
    }
  }

  /// Runs adb and returns raw stdout bytes (e.g. `exec-out screencap -p`).
  Future<List<int>> runBytes(List<String> args, {String? serial}) async {
    final r = await Process.run(path, _args(args, serial), stdoutEncoding: null, stderrEncoding: _utf8);
    if (r.exitCode != 0) throw AdbException((r.stderr as String).trim());
    return r.stdout as List<int>;
  }

  Future<Process> start(List<String> args, {String? serial}) =>
      Process.start(path, _args(args, serial));

  /// Runs `adb shell <cmd>` and returns stdout (with `\r` removed).
  Future<String> shell(String serial, String cmd) async {
    final r = await run(['shell', cmd], serial: serial);
    final out = (r.stdout as String).replaceAll('\r', '');
    if (r.exitCode != 0) {
      final err = (r.stderr as String).trim();
      throw AdbException(err.isNotEmpty ? err : out.trim());
    }
    return out;
  }

  Future<void> startServer() async {
    await run(['start-server']);
  }

  Future<List<AdbDevice>> devices() async {
    final r = await run(['devices', '-l']);
    final lines = (r.stdout as String).replaceAll('\r', '').split('\n');
    final result = <AdbDevice>[];
    for (final line in lines) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('List of devices') || t.startsWith('*')) continue;
      final parts = t.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      final serial = parts[0];
      final stateStr = parts[1] == 'no' ? 'no permissions' : parts[1];
      final state = switch (stateStr) {
        'device' => DeviceState.device,
        'unauthorized' => DeviceState.unauthorized,
        'offline' => DeviceState.offline,
        'no permissions' => DeviceState.noPermissions,
        _ => DeviceState.unknown,
      };
      String? model;
      for (final part in parts.skip(2)) {
        if (part.startsWith('model:')) model = part.substring(6).replaceAll('_', ' ');
      }
      result.add(AdbDevice(serial, state, model));
    }
    return result;
  }
}
