import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../l10n.dart';

import 'adb.dart';

/// Android key codes used by the live screen.
abstract final class AKey {
  static const home = 3;
  static const back = 4;
  static const dpadUp = 19;
  static const dpadDown = 20;
  static const dpadLeft = 21;
  static const dpadRight = 22;
  static const volumeUp = 24;
  static const volumeDown = 25;
  static const power = 26;
  static const a = 29;
  static const tab = 61;
  static const enter = 66;
  static const del = 67; // backspace
  static const pageUp = 92;
  static const pageDown = 93;
  static const escape = 111;
  static const forwardDel = 112;
  static const moveHome = 122;
  static const moveEnd = 123;
  static const appSwitch = 187;
}

/// Minimal scrcpy client (protocol of scrcpy v5): pushes the bundled server,
/// opens the video + control sockets through `adb forward`, parses the video
/// stream into H.264 packets, and serializes control messages.
class ScrcpyClient {
  ScrcpyClient(this.serial);

  final String serial;
  static const _deviceJar = '/data/local/tmp/scrcpy-server.jar';

  Process? _server;
  Socket? _video;
  Socket? _control;
  int? _port;
  bool _closed = false;
  final _serverLog = StringBuffer();

  String deviceName = '';
  int width = 0;
  int height = 0;

  /// Annex-B packets (config packets merged into the following packet).
  final _packets = StreamController<Uint8List>();
  Stream<Uint8List> get packets => _packets.stream;

  /// Emits (width, height) whenever the capture session changes (rotation).
  final _sessions = StreamController<(int, int)>.broadcast();
  Stream<(int, int)> get sessions => _sessions.stream;

  final _closedCompleter = Completer<String?>();

  /// Completes with an error message (or null) when the stream ends.
  Future<String?> get done => _closedCompleter.future;

  static String get bundleDir =>
      p.join(File(Platform.resolvedExecutable).parent.path, 'scrcpy');

  static String get serverVersion {
    try {
      return File(p.join(bundleDir, 'VERSION')).readAsStringSync().trim();
    } catch (_) {
      return '5.0.1';
    }
  }

  Future<void> start({int maxSize = 1280, int bitRate = 8000000, int maxFps = 60}) async {
    final adb = Adb.instance;
    final serverFile = File(p.join(bundleDir, 'scrcpy-server'));
    if (!serverFile.existsSync()) {
      throw AdbException(t('scrcpy sunucusu bulunamadı: {path}', {'path': serverFile.path}));
    }
    var r = await adb.run(['push', serverFile.path, _deviceJar], serial: serial);
    if (r.exitCode != 0) throw AdbException(t('Sunucu telefona kopyalanamadı: {err}', {'err': '${r.stderr}'.trim()}));

    final scid = Random().nextInt(0x7FFFFFFF).toRadixString(16).padLeft(8, '0');
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _port = probe.port;
    await probe.close();
    r = await adb.run(['forward', 'tcp:$_port', 'localabstract:scrcpy_$scid'], serial: serial);
    if (r.exitCode != 0) throw AdbException(t('adb forward başarısız: {err}', {'err': '${r.stderr}'.trim()}));

    _server = await adb.start([
      'shell',
      'CLASSPATH=$_deviceJar',
      'app_process',
      '/',
      'com.genymobile.scrcpy.Server',
      serverVersion,
      'scid=$scid',
      'log_level=info',
      'tunnel_forward=true',
      'audio=false',
      'video_codec=h264',
      'max_size=$maxSize',
      'video_bit_rate=$bitRate',
      'max_fps=$maxFps',
      'stay_awake=true',
      'clipboard_autosync=false',
    ], serial: serial);
    _server!.stdout.transform(const Utf8Decoder(allowMalformed: true)).listen(_log);
    _server!.stderr.transform(const Utf8Decoder(allowMalformed: true)).listen(_log);
    var serverExited = false;
    _server!.exitCode.then((_) {
      serverExited = true;
      _finish(_lastServerError() ?? t('Telefondaki ekran sunucusu kapandı'));
    });

    // The adb forward accepts the TCP connection even before the server
    // listens; the dummy byte tells us the device side is really connected.
    final reader = _SocketReader();
    for (var attempt = 0;; attempt++) {
      if (serverExited || _closed) {
        throw AdbException(_lastServerError() ?? t('Ekran sunucusu başlatılamadı'));
      }
      if (attempt > 100) throw AdbException(t('Telefona bağlanılamadı (zaman aşımı)'));
      Socket? s;
      try {
        s = await Socket.connect(InternetAddress.loopbackIPv4, _port!,
            timeout: const Duration(seconds: 2));
        s.setOption(SocketOption.tcpNoDelay, true);
        reader.attach(s);
        await reader.read(1).timeout(const Duration(seconds: 2));
        _video = s;
        break;
      } catch (_) {
        reader.detach();
        s?.destroy();
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    _control = await Socket.connect(InternetAddress.loopbackIPv4, _port!);
    _control!.setOption(SocketOption.tcpNoDelay, true);
    // Drain device messages (clipboard etc.); not used yet.
    _control!.listen((_) {}, onError: (_) {}, onDone: () {});

    final nameBytes = await reader.read(64);
    final end = nameBytes.indexOf(0);
    deviceName = utf8.decode(end < 0 ? nameBytes : nameBytes.sublist(0, end), allowMalformed: true);

    final codec = ByteData.sublistView(await reader.read(4)).getUint32(0);
    if (codec != 0x68323634) throw AdbException(t('Beklenmeyen video biçimi'));

    final session = await reader.read(12);
    if (session[0] & 0x80 == 0) throw AdbException(t('Beklenmeyen video akışı'));
    final bd = ByteData.sublistView(session);
    width = bd.getUint32(4);
    height = bd.getUint32(8);

    unawaited(_pump(reader));
  }

  Future<void> _pump(_SocketReader reader) async {
    Uint8List? config;
    try {
      while (!_closed) {
        final header = await reader.read(12);
        final bd = ByteData.sublistView(header);
        if (header[0] & 0x80 != 0) {
          width = bd.getUint32(4);
          height = bd.getUint32(8);
          _sessions.add((width, height));
          continue;
        }
        final len = bd.getUint32(8);
        final data = await reader.read(len);
        if (header[0] & 0x40 != 0) {
          config = data;
          continue;
        }
        if (config != null) {
          final merged = Uint8List(config.length + data.length)
            ..setAll(0, config)
            ..setAll(config.length, data);
          config = null;
          _packets.add(merged);
        } else {
          _packets.add(data);
        }
      }
    } catch (_) {
      _finish(_closed ? null : (_lastServerError() ?? t('Bağlantı kesildi')));
    }
  }

  void _log(String s) {
    _serverLog.write(s);
    if (_serverLog.length > 20000) {
      final t = _serverLog.toString();
      _serverLog
        ..clear()
        ..write(t.substring(t.length - 10000));
    }
  }

  String? _lastServerError() {
    final lines = _serverLog.toString().split('\n').map((l) => l.trim()).toList();
    for (final l in lines.reversed) {
      if (l.contains('ERROR') || l.contains('Exception')) return l;
    }
    return null;
  }

  void _finish(String? error) {
    if (!_closedCompleter.isCompleted) _closedCompleter.complete(error);
    stop();
  }

  Future<void> stop() async {
    if (_closed) return;
    _closed = true;
    _video?.destroy();
    _control?.destroy();
    _server?.kill();
    await _packets.close();
    await _sessions.close();
    if (_port != null) {
      await Adb.instance.run(['forward', '--remove', 'tcp:$_port'], serial: serial);
    }
    if (!_closedCompleter.isCompleted) _closedCompleter.complete(null);
  }

  // ---- control messages -------------------------------------------------

  void _send(Uint8List msg) {
    if (_closed) return;
    try {
      _control?.add(msg);
    } catch (_) {}
  }

  void keycode(int code, {required bool down, int repeat = 0, int meta = 0}) {
    final b = ByteData(14)
      ..setUint8(0, 0)
      ..setUint8(1, down ? 0 : 1)
      ..setUint32(2, code)
      ..setUint32(6, repeat)
      ..setUint32(10, meta);
    _send(b.buffer.asUint8List());
  }

  void pressKey(int code, {int meta = 0}) {
    keycode(code, down: true, meta: meta);
    keycode(code, down: false, meta: meta);
  }

  void text(String text) {
    final bytes = utf8.encode(text);
    final n = min(bytes.length, 300);
    final b = ByteData(5 + n)
      ..setUint8(0, 1)
      ..setUint32(1, n);
    final out = b.buffer.asUint8List()..setAll(5, bytes.take(n));
    _send(out);
  }

  /// action: 0 = down, 1 = up, 2 = move. Coordinates in video frame pixels.
  void touch(int action, int x, int y) {
    final b = ByteData(32)
      ..setUint8(0, 2)
      ..setUint8(1, action)
      ..setUint64(2, 0xFFFFFFFFFFFFFFFE) // generic finger
      ..setInt32(10, x)
      ..setInt32(14, y)
      ..setUint16(18, width)
      ..setUint16(20, height)
      ..setUint16(22, action == 1 ? 0 : 0xFFFF) // pressure
      ..setUint32(24, 0)
      ..setUint32(28, 0);
    _send(b.buffer.asUint8List());
  }

  /// hscroll/vscroll in "wheel notches" (-16..16).
  void scroll(int x, int y, double hscroll, double vscroll) {
    int fp(double v) {
      final n = (v / 16).clamp(-1.0, 1.0);
      return n >= 1 ? 0x7FFF : (n * 0x8000).round();
    }

    final b = ByteData(21)
      ..setUint8(0, 3)
      ..setInt32(1, x)
      ..setInt32(5, y)
      ..setUint16(9, width)
      ..setUint16(11, height)
      ..setInt16(13, fp(hscroll))
      ..setInt16(15, fp(vscroll))
      ..setUint32(17, 0);
    _send(b.buffer.asUint8List());
  }

  void backOrScreenOn() {
    _send(Uint8List.fromList([4, 0]));
    _send(Uint8List.fromList([4, 1]));
  }

  void expandNotifications() => _send(Uint8List.fromList([5]));
  void rotate() => _send(Uint8List.fromList([11]));
}

/// Buffered exact-length reads from a socket.
class _SocketReader {
  StreamSubscription<Uint8List>? _sub;
  final _chunks = <Uint8List>[];
  int _available = 0;
  int _offset = 0; // offset in first chunk
  Completer<void>? _waiter;
  bool _done = false;

  void attach(Socket s) {
    detach();
    _done = false;
    _sub = s.listen((data) {
      _chunks.add(data);
      _available += data.length;
      _wake();
    }, onDone: () {
      _done = true;
      _wake();
    }, onError: (_) {
      _done = true;
      _wake();
    });
  }

  void detach() {
    _sub?.cancel();
    _sub = null;
    _chunks.clear();
    _available = 0;
    _offset = 0;
  }

  void _wake() {
    final w = _waiter;
    _waiter = null;
    w?.complete();
  }

  Future<Uint8List> read(int n) async {
    while (_available < n) {
      if (_done) throw const SocketException('closed');
      _waiter = Completer<void>();
      await _waiter!.future;
    }
    final out = Uint8List(n);
    var filled = 0;
    while (filled < n) {
      final c = _chunks.first;
      final take = min(n - filled, c.length - _offset);
      out.setRange(filled, filled + take, c, _offset);
      filled += take;
      _offset += take;
      if (_offset == c.length) {
        _chunks.removeAt(0);
        _offset = 0;
      }
    }
    _available -= n;
    return out;
  }
}
