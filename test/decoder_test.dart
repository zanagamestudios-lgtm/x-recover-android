import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:x_recover_android/services/video_decoder.dart';

void main() {
  final dir = '${Directory.current.path}${Platform.pathSeparator}windows${Platform.pathSeparator}scrcpy';
  test('FFmpeg H.264 decoder loads and accepts garbage without crashing', () async {
    final d = await VideoDecoder.start(dir);
    d.push(Uint8List.fromList([0, 0, 0, 1, 0x67, 1, 2, 3]));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    d.dispose();
  }, skip: !Directory(dir).existsSync());
}
