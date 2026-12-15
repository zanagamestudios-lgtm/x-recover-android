import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'demo.dart';
import 'services/adb.dart';
import 'services/device_info.dart';
import 'services/fs_utils.dart';
import 'services/platform.dart';

/// Global app state: connected devices, selected device, backup folder.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  final adb = Adb.instance;
  List<AdbDevice> devices = [];
  String? selectedSerial;
  DeviceInfo? info;
  String? error;
  bool adbReady = false;
  String? backupRoot;
  int busyCount = 0; // >0 while a backup runs (prevents device switching surprises)

  Timer? _timer;
  bool _polling = false;
  Settings? _prefs;

  AdbDevice? get selected {
    for (final d in devices) {
      if (d.serial == selectedSerial) return d;
    }
    return null;
  }

  bool get connected => selected?.state == DeviceState.device;

  /// Folder for the selected device inside the backup root.
  String? get deviceRoot {
    final i = info;
    if (backupRoot == null || i == null) return null;
    return p.join(backupRoot!, safeName('${i.displayName} (${i.serial})'));
  }

  Future<void> init() async {
    if (Demo.enabled) {
      devices = Demo.devices();
      selectedSerial = Demo.serial;
      info = Demo.info();
      adbReady = true;
      backupRoot = Demo.root;
      notifyListeners();
      return;
    }
    _prefs = await Settings.load();
    backupRoot = _prefs!.getString('backupRoot');
    if (backupRoot == null) {
      final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
      if (home != null) backupRoot = p.join(home, 'Documents', 'X Recover Android');
    }
    try {
      await adb.startServer();
      adbReady = true;
    } catch (e) {
      error = e.toString();
    }
    notifyListeners();
    await _poll();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  Future<void> setBackupRoot(String path) async {
    backupRoot = path;
    await _prefs?.setString('backupRoot', path);
    notifyListeners();
  }

  void select(String serial) {
    if (serial == selectedSerial) return;
    selectedSerial = serial;
    info = null;
    notifyListeners();
    refreshInfo();
  }

  Future<void> refreshInfo() async {
    final s = selectedSerial;
    if (s == null || !connected) return;
    try {
      final i = await DeviceInfo.load(s);
      if (selectedSerial == s) {
        info = i;
        error = null;
        notifyListeners();
      }
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  int _tick = 0;
  Future<void> _poll() async {
    if (_polling) return;
    _polling = true;
    try {
      final list = await adb.devices();
      adbReady = true;
      final changed = !listEquals(list, devices);
      devices = list;
      final wasConnected = info != null;
      if (selectedSerial == null || !list.any((d) => d.serial == selectedSerial)) {
        final pick = list.where((d) => d.state == DeviceState.device).firstOrNull ??
            list.firstOrNull;
        selectedSerial = pick?.serial;
        info = null;
      }
      if (!connected) info = null;
      if (changed || wasConnected != (info != null)) notifyListeners();
      // Refresh battery/storage every ~20 s, or immediately when newly connected.
      if (connected && (info == null || ++_tick % 10 == 0)) await refreshInfo();
    } catch (e) {
      adbReady = false;
      error = e.toString();
      notifyListeners();
    } finally {
      _polling = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
