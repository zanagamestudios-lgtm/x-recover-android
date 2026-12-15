import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import '../l10n.dart';

/// A decoded RGBA frame.
class VideoFrame {
  VideoFrame(this.width, this.height, this.rgba);
  final int width;
  final int height;
  final Uint8List rgba;
}

/// H.264 decoder running FFmpeg (libavcodec, bundled with scrcpy) in a
/// background isolate. Packets go in, RGBA frames come out.
class VideoDecoder {
  VideoDecoder._(this._isolate, this._toIsolate, this._fromIsolate, this.frames);

  final Isolate _isolate;
  final SendPort _toIsolate;
  final ReceivePort _fromIsolate;
  final Stream<VideoFrame> frames;

  static Future<VideoDecoder> start(String dllDir) async {
    final rp = ReceivePort();
    final ready = Completer<SendPort>();
    final controller = StreamController<VideoFrame>();
    final isolate = await Isolate.spawn(_decoderMain, [rp.sendPort, dllDir]);
    rp.listen((msg) {
      if (msg is SendPort) {
        ready.complete(msg);
      } else if (msg is List && msg[0] == 'frame') {
        controller.add(VideoFrame(msg[1] as int, msg[2] as int,
            (msg[3] as TransferableTypedData).materialize().asUint8List()));
      } else if (msg is List && msg[0] == 'error') {
        // The isolate has no UI language; translate its (Turkish) message here.
        final err = Exception(t('Video çözücü yüklenemedi: {e}', {'e': t(msg[1] as String)}));
        if (!ready.isCompleted) {
          ready.completeError(err);
        } else {
          controller.addError(err);
        }
      }
    });
    final sp = await ready.future;
    return VideoDecoder._(isolate, sp, rp, controller.stream);
  }

  /// Feeds one Annex-B packet (config packets already merged).
  void push(Uint8List packet) =>
      _toIsolate.send(['packet', TransferableTypedData.fromList([packet])]);

  /// Tells the decoder the previous frame was displayed (frame pacing).
  void ack() => _toIsolate.send(['ack']);

  void dispose() {
    _toIsolate.send(['stop']);
    _fromIsolate.close();
    Future.delayed(const Duration(milliseconds: 300), () => _isolate.kill());
  }
}

// ---------------------------------------------------------------------------
// Isolate side

typedef _PtrFromInt = Pointer<Void> Function(Int32);
typedef _PtrFromIntD = Pointer<Void> Function(int);
typedef _PtrFromPtr = Pointer<Void> Function(Pointer<Void>);
typedef _PtrNoArg = Pointer<Void> Function();
typedef _IntPtrPtrPtr = Int32 Function(Pointer<Void>, Pointer<Void>, Pointer<Void>);
typedef _IntPtrPtrPtrD = int Function(Pointer<Void>, Pointer<Void>, Pointer<Void>);
typedef _IntPtrPtr = Int32 Function(Pointer<Void>, Pointer<Void>);
typedef _IntPtrPtrD = int Function(Pointer<Void>, Pointer<Void>);
typedef _IntPtrInt = Int32 Function(Pointer<Void>, Int32);
typedef _IntPtrIntD = int Function(Pointer<Void>, int);
typedef _VoidPtr = Void Function(Pointer<Void>);
typedef _VoidPtrD = void Function(Pointer<Void>);
typedef _OptSet = Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Int32);
typedef _OptSetD = int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, int);

const _avCodecIdH264 = 27;
// AVPacket (libavcodec 63)
const _pktData = 24;
// AVFrame (libavutil 61)
const _frameLinesize = 64;
const _frameWidth = 104;
const _frameHeight = 108;
const _frameFormat = 116;
const _pixFmtYuv420p = 0;
const _pixFmtYuvj420p = 12;

DynamicLibrary _open(String dir, String prefix) {
  final f = Directory(dir)
      .listSync()
      .whereType<File>()
      .firstWhere((f) => p.basename(f.path).startsWith(prefix) && f.path.endsWith('.dll'));
  return DynamicLibrary.open(f.path);
}

void _decoderMain(List<Object?> args) {
  final toMain = args[0] as SendPort;
  final dllDir = args[1] as String;
  final rp = ReceivePort();

  late final Pointer<Void> ctx;
  late final Pointer<Void> pkt;
  late final Pointer<Void> frame;
  late final _IntPtrPtrD sendPacket;
  late final _IntPtrPtrD receiveFrame;
  late final _IntPtrIntD newPacket;
  late final _VoidPtrD packetUnref;
  late final _VoidPtrD frameUnref;

  try {
    // Load dependencies first so avcodec's imports resolve from memory.
    final avutil = _open(dllDir, 'avutil-');
    try {
      _open(dllDir, 'swresample-');
    } catch (_) {}
    final avcodec = _open(dllDir, 'avcodec-');

    final findDecoder =
        avcodec.lookupFunction<_PtrFromInt, _PtrFromIntD>('avcodec_find_decoder');
    final allocContext =
        avcodec.lookupFunction<_PtrFromPtr, _PtrFromPtr>('avcodec_alloc_context3');
    final open2 = avcodec.lookupFunction<_IntPtrPtrPtr, _IntPtrPtrPtrD>('avcodec_open2');
    final packetAlloc = avcodec.lookupFunction<_PtrNoArg, _PtrNoArg>('av_packet_alloc');
    newPacket = avcodec.lookupFunction<_IntPtrInt, _IntPtrIntD>('av_new_packet');
    packetUnref = avcodec.lookupFunction<_VoidPtr, _VoidPtrD>('av_packet_unref');
    sendPacket = avcodec.lookupFunction<_IntPtrPtr, _IntPtrPtrD>('avcodec_send_packet');
    receiveFrame = avcodec.lookupFunction<_IntPtrPtr, _IntPtrPtrD>('avcodec_receive_frame');
    final frameAlloc = avutil.lookupFunction<_PtrNoArg, _PtrNoArg>('av_frame_alloc');
    frameUnref = avutil.lookupFunction<_VoidPtr, _VoidPtrD>('av_frame_unref');
    final optSet = avutil.lookupFunction<_OptSet, _OptSetD>('av_opt_set');

    final codec = findDecoder(_avCodecIdH264);
    if (codec == nullptr) throw Exception('H.264 çözücü bulunamadı');
    ctx = allocContext(codec);
    void opt(String k, String v) {
      final a = k.toNativeUtf8();
      final b = v.toNativeUtf8();
      optSet(ctx, a, b, 0);
      malloc.free(a);
      malloc.free(b);
    }

    opt('flags', '+low_delay');
    opt('threads', '1');
    if (open2(ctx, codec, nullptr) < 0) throw Exception('avcodec_open2 başarısız');
    pkt = packetAlloc();
    frame = frameAlloc();
  } catch (e) {
    toMain.send(['error', '$e'.replaceFirst('Exception: ', '')]);
    return;
  }

  toMain.send(rp.sendPort);

  var awaitingAck = false;
  final clamp = Uint8List(1024 + 512);
  for (var i = 0; i < clamp.length; i++) {
    final v = i - 512;
    clamp[i] = v < 0 ? 0 : (v > 255 ? 255 : v);
  }

  rp.listen((msg) {
    final m = msg as List;
    switch (m[0]) {
      case 'stop':
        rp.close();
        return;
      case 'ack':
        awaitingAck = false;
        return;
      case 'packet':
        final data = (m[1] as TransferableTypedData).materialize().asUint8List();
        if (newPacket(pkt, data.length) < 0) return;
        final dst = Pointer<Pointer<Uint8>>.fromAddress(pkt.address + _pktData).value;
        dst.asTypedList(data.length).setAll(0, data);
        sendPacket(ctx, pkt);
        packetUnref(pkt);
        while (receiveFrame(ctx, frame) == 0) {
          if (!awaitingAck) {
            final out = _convert(frame, clamp);
            if (out != null) {
              awaitingAck = true;
              toMain.send(['frame', out.$1, out.$2, TransferableTypedData.fromList([out.$3])]);
            }
          }
          frameUnref(frame);
        }
    }
  });
}

/// YUV420P → RGBA (BT.601 limited range, integer math).
(int, int, Uint8List)? _convert(Pointer<Void> frame, Uint8List clamp) {
  final a = frame.address;
  final fmt = Pointer<Int32>.fromAddress(a + _frameFormat).value;
  if (fmt != _pixFmtYuv420p && fmt != _pixFmtYuvj420p) return null;
  final w = Pointer<Int32>.fromAddress(a + _frameWidth).value;
  final h = Pointer<Int32>.fromAddress(a + _frameHeight).value;
  final ls = Pointer<Int32>.fromAddress(a + _frameLinesize).asTypedList(3);
  final data = Pointer<Int64>.fromAddress(a).asTypedList(3);
  final ly = ls[0], lu = ls[1], lv = ls[2];
  final yP = Pointer<Uint8>.fromAddress(data[0]).asTypedList(ly * h);
  final uP = Pointer<Uint8>.fromAddress(data[1]).asTypedList(lu * ((h + 1) >> 1));
  final vP = Pointer<Uint8>.fromAddress(data[2]).asTypedList(lv * ((h + 1) >> 1));
  final out = Uint8List(w * h * 4);
  final o32 = out.buffer.asUint32List();
  var oi = 0;
  for (var y = 0; y < h; y++) {
    final yRow = y * ly;
    final cRow = (y >> 1) * lu;
    final vRow = (y >> 1) * lv;
    for (var x = 0; x < w; x++) {
      final c = 298 * (yP[yRow + x] - 16) + 128;
      final cx = x >> 1;
      final d = uP[cRow + cx] - 128;
      final e = vP[vRow + cx] - 128;
      final r = clamp[((c + 409 * e) >> 8) + 512];
      final g = clamp[((c - 100 * d - 208 * e) >> 8) + 512];
      final b = clamp[((c + 516 * d) >> 8) + 512];
      o32[oi++] = 0xFF000000 | (b << 16) | (g << 8) | r;
    }
  }
  return (w, h, out);
}
