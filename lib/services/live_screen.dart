import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../l10n.dart';

import 'adb.dart';
import 'scrcpy.dart';
import 'video_decoder.dart';

enum LiveState { idle, starting, running, error }

/// Owns the scrcpy connection + decoder, screenshots and screen recording.
class LiveScreen extends ChangeNotifier {
  LiveScreen._();
  static final LiveScreen instance = LiveScreen._();

  LiveState state = LiveState.idle;
  String? error;
  String? serial;
  ScrcpyClient? client;
  VideoDecoder? _decoder;
  ui.Image? image;

  bool recording = false;
  bool savingRecording = false;
  DateTime? recordingStarted;
  Process? _rec;
  String? _recRemote;

  /// Last user-facing notice (screenshot saved, recording saved, errors).
  final notices = StreamController<(String, String, bool)>.broadcast(); // title, path/body, ok

  /// True while the screen is shown in the separate (pop-out) window.
  bool detached = false;

  /// Resolution for this window's stream (sidebar: small, pop-out: larger).
  int maxSize = 800;

  /// Demo mode: show a still picture as the live screen.
  void showStill(ScrcpyClient c, ui.Image img) {
    client = c;
    serial = c.serial;
    image = img;
    state = LiveState.running;
    notifyListeners();
  }

  bool get active => state == LiveState.starting || state == LiveState.running;

  /// `%USERPROFILE%\Pictures\X Recover` (Mac: ~/Pictures/X Recover).
  static String get mediaFolder {
    final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '.';
    return p.join(home, 'Pictures', 'X Recover');
  }

  Future<void> start(String serial) async {
    if (active) await stop();
    this.serial = serial;
    state = LiveState.starting;
    error = null;
    notifyListeners();
    final c = ScrcpyClient(serial);
    client = c;
    try {
      final decoder = await VideoDecoder.start(ScrcpyClient.bundleDir);
      _decoder = decoder;
      await c.start(maxSize: maxSize, bitRate: maxSize > 1000 ? 8000000 : 4000000, maxFps: maxSize > 1000 ? 60 : 30);
      if (client != c) return; // stopped meanwhile
      c.packets.listen(decoder.push);
      decoder.frames.listen(_onFrame, onError: (Object e) => _fail(e.toString()));
      c.done.then((err) {
        if (client == c && err != null) _fail(err);
      });
      state = LiveState.running;
      notifyListeners();
    } catch (e) {
      if (client == c) _fail(e.toString());
    }
  }

  void _onFrame(VideoFrame f) {
    ui.decodeImageFromPixels(f.rgba, f.width, f.height, ui.PixelFormat.rgba8888, (img) {
      if (state != LiveState.running) {
        img.dispose();
        return;
      }
      final old = image;
      image = img;
      _decoder?.ack();
      notifyListeners();
      old?.dispose();
    });
  }

  void _fail(String message) {
    _teardown();
    state = LiveState.error;
    error = message.replaceFirst('Exception: ', '');
    notifyListeners();
  }

  void _teardown() {
    final c = client;
    client = null;
    c?.stop();
    _decoder?.dispose();
    _decoder = null;
    image?.dispose();
    image = null;
  }

  Future<void> stop() async {
    _teardown();
    if (recording) await _stopRecording();
    state = LiveState.idle;
    notifyListeners();
  }

  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}-${two(n.month)}-${two(n.day)} ${two(n.hour)}.${two(n.minute)}.${two(n.second)}';
  }

  /// Full-resolution PNG via `screencap`.
  Future<void> screenshot() async {
    final s = serial;
    if (s == null) return;
    try {
      final bytes = await Adb.instance.runBytes(['exec-out', 'screencap', '-p'], serial: s);
      if (bytes.length < 100) throw Exception(t('Boş görüntü'));
      await Directory(mediaFolder).create(recursive: true);
      final f = File(p.join(mediaFolder, '${t('Ekran Görüntüsü')} ${_stamp()}.png'));
      await f.writeAsBytes(bytes);
      notices.add((t('Ekran görüntüsü kaydedildi'), f.path, true));
    } catch (e) {
      notices.add((t('Ekran görüntüsü alınamadı'), '$e'.replaceFirst('Exception: ', ''), false));
    }
  }

  Future<void> toggleRecording() async {
    if (savingRecording) return;
    if (recording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    final s = serial;
    if (s == null) return;
    _recRemote = '/sdcard/xrecover_kayit_${DateTime.now().millisecondsSinceEpoch}.mp4';
    final proc = await Adb.instance.start(['shell', 'screenrecord', '--bit-rate', '8000000', _recRemote!], serial: s);
    proc.stdout.drain<void>();
    proc.stderr.drain<void>();
    _rec = proc;
    recording = true;
    recordingStarted = DateTime.now();
    notifyListeners();
    // screenrecord stops by itself after 3 minutes on most phones.
    proc.exitCode.then((_) {
      if (_rec == proc && recording) _saveRecording(s);
    });
  }

  Future<void> _stopRecording() async {
    final s = serial;
    final proc = _rec;
    if (s == null || proc == null) return;
    await Adb.instance.run(
        ['shell', 'pkill -2 screenrecord 2>/dev/null || kill -2 \$(pidof screenrecord)'], serial: s);
    await proc.exitCode.timeout(const Duration(seconds: 6), onTimeout: () {
      proc.kill();
      return -1;
    });
    if (recording) await _saveRecording(s);
  }

  Future<void> _saveRecording(String s) async {
    recording = false;
    savingRecording = true;
    _rec = null;
    notifyListeners();
    final remote = _recRemote!;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 800)); // let the muxer finish
      await Directory(mediaFolder).create(recursive: true);
      final dest = p.join(mediaFolder, '${t('Ekran Kaydı')} ${_stamp()}.mp4');
      final r = await Adb.instance.run(['pull', remote, dest], serial: s);
      if (r.exitCode != 0) throw Exception((r.stderr as String).trim());
      notices.add((t('Ekran kaydı kaydedildi'), dest, true));
    } catch (e) {
      notices.add((t('Ekran kaydı alınamadı'), '$e'.replaceFirst('Exception: ', ''), false));
    } finally {
      await Adb.instance.run(['shell', 'rm', '-f', remote], serial: s);
      savingRecording = false;
      recordingStarted = null;
      notifyListeners();
    }
  }
}
