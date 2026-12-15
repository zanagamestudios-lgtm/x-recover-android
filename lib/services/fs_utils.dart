import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

import '../demo.dart';
import '../l10n.dart';

typedef _CreateHardLinkNative = Int32 Function(
    Pointer<Utf16> newName, Pointer<Utf16> existing, Pointer<Void> sa);
typedef _CreateHardLinkDart = int Function(
    Pointer<Utf16> newName, Pointer<Utf16> existing, Pointer<Void> sa);
typedef _LinkNative = Int32 Function(Pointer<Utf8> existing, Pointer<Utf8> newName);
typedef _LinkDart = int Function(Pointer<Utf8> existing, Pointer<Utf8> newName);

typedef _FreeNative = Int32 Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>, Pointer<Uint64>);
typedef _FreeDart = int Function(Pointer<Utf16>, Pointer<Uint64>, Pointer<Uint64>, Pointer<Uint64>);

typedef _ExecStateNative = Uint32 Function(Uint32);
typedef _ExecStateDart = int Function(int);
_ExecStateDart? _execState;

/// Keeps Windows from sleeping while [on] (long backups); display may still turn off.
void preventSleep(bool on) {
  if (!Platform.isWindows) return;
  try {
    _execState ??= DynamicLibrary.open('kernel32.dll')
        .lookupFunction<_ExecStateNative, _ExecStateDart>('SetThreadExecutionState');
    const esContinuous = 0x80000000, esSystemRequired = 0x00000001;
    _execState!(on ? (esContinuous | esSystemRequired) : esContinuous);
  } catch (_) {}
}

_CreateHardLinkDart? _winLink;
_FreeDart? _winFree;

/// Free bytes available to the user on the volume containing [path].
int? freeSpace(String path) {
  if (Demo.enabled) return Demo.freeBytes;
  if (!Platform.isWindows) return null;
  try {
    _winFree ??= DynamicLibrary.open('kernel32.dll')
        .lookupFunction<_FreeNative, _FreeDart>('GetDiskFreeSpaceExW');
    var dir = Directory(path);
    while (!dir.existsSync() && dir.parent.path != dir.path) {
      dir = dir.parent;
    }
    final s = dir.path.toNativeUtf16();
    final avail = calloc<Uint64>();
    try {
      return _winFree!(s, avail, nullptr, nullptr) != 0 ? avail.value : null;
    } finally {
      calloc.free(s);
      calloc.free(avail);
    }
  } catch (_) {
    return null;
  }
}
_LinkDart? _posixLink;

/// Creates a hard link at [linkPath] pointing to [target]. Falls back to a
/// copy when the file system does not support hard links (FAT/exFAT, network).
/// Returns true if a link (not a copy) was created.
Future<bool> linkOrCopy(String target, String linkPath) async {
  if (await File(linkPath).exists()) return true;
  await Directory(File(linkPath).parent.path).create(recursive: true);
  if (_hardLink(target, linkPath)) return true;
  await File(target).copy(linkPath);
  final m = await File(target).lastModified();
  await File(linkPath).setLastModified(m);
  return false;
}

bool _hardLink(String target, String linkPath) {
  try {
    if (Platform.isWindows) {
      _winLink ??= DynamicLibrary.open('kernel32.dll')
          .lookupFunction<_CreateHardLinkNative, _CreateHardLinkDart>('CreateHardLinkW');
      final a = linkPath.toNativeUtf16();
      final b = target.toNativeUtf16();
      try {
        return _winLink!(a, b, nullptr) != 0;
      } finally {
        calloc.free(a);
        calloc.free(b);
      }
    } else {
      _posixLink ??=
          DynamicLibrary.process().lookupFunction<_LinkNative, _LinkDart>('link');
      final a = target.toNativeUtf8();
      final b = linkPath.toNativeUtf8();
      try {
        return _posixLink!(a, b) == 0;
      } finally {
        calloc.free(a);
        calloc.free(b);
      }
    }
  } catch (_) {
    return false;
  }
}

/// Makes a string safe to use as a single file/folder name on Windows & macOS.
String safeName(String name) {
  var s = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
  s = s.replaceAll(RegExp(r'[. ]+$'), '');
  if (s.isEmpty) s = '_';
  const reserved = {
    'CON', 'PRN', 'AUX', 'NUL', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6',
    'COM7', 'COM8', 'COM9', 'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6',
    'LPT7', 'LPT8', 'LPT9'
  };
  if (reserved.contains(s.split('.').first.toUpperCase())) s = '_$s';
  if (s.length > 150) s = s.substring(0, 150);
  return s;
}

String formatBytes(num? bytes) {
  if (bytes == null) return '—';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  final digits = i == 0 ? 0 : (v >= 100 ? 0 : 1);
  return '${fmtDecimal(v, digits)} ${units[i]}';
}

String formatDuration(Duration d) {
  if (d.inHours > 0) return t('{h} sa {m} dk', {'h': d.inHours, 'm': d.inMinutes % 60});
  if (d.inMinutes > 0) return t('{m} dk {s} sn', {'m': d.inMinutes, 's': d.inSeconds % 60});
  return t('{s} sn', {'s': d.inSeconds});
}
