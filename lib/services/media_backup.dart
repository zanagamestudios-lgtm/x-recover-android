import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../l10n.dart';
import 'adb.dart';
import 'fs_utils.dart';
import 'layout.dart';

class MediaItem {
  MediaItem({
    required this.path,
    required this.bucket,
    required this.size,
    required this.taken,
    required this.isVideo,
    required this.favorite,
    required this.mime,
  });

  final String path; // absolute device path
  final String bucket; // album name as the phone shows it
  final int size;
  final DateTime taken;
  final bool isVideo;
  final bool favorite;
  final String mime;

  String get fileName => p.posix.basename(path);
  String get _lower => path.toLowerCase();
  bool get isScreenshot =>
      !isVideo && (_lower.contains('/screenshots/') || bucket.toLowerCase().contains('screenshot'));
  bool get isScreenRecording =>
      isVideo &&
      (_lower.contains('/screenrecord') ||
          _lower.contains('/screen recordings/') ||
          bucket.toLowerCase().contains('screen record') ||
          _lower.contains('/screenshots/'));

  /// "Ortam Türleri" folders this item belongs to (Turkish names; see [Layout.type]).
  List<String> get mediaTypes => [
        isVideo ? 'Videolar' : 'Fotoğraflar',
        if (isScreenshot) 'Ekran Görüntüleri',
        if (isScreenRecording) 'Ekran Kayıtları',
        if (favorite) 'Favoriler',
        if (mime == 'image/gif') 'Hareketli (GIF)',
      ];
}

class MediaScanResult {
  MediaScanResult(this.items);
  final List<MediaItem> items;

  int get photoCount => items.where((e) => !e.isVideo).length;
  int get videoCount => items.where((e) => e.isVideo).length;
  int get totalBytes => items.fold(0, (a, b) => a + b.size);

  Map<String, List<MediaItem>> get albums {
    final m = <String, List<MediaItem>>{};
    for (final i in items) {
      (m[i.bucket] ??= []).add(i);
    }
    final keys = m.keys.toList()
      ..sort((a, b) => m[b]!.length.compareTo(m[a]!.length));
    return {for (final k in keys) k: m[k]!};
  }
}

/// Reads the phone's MediaStore (the same index the Gallery app uses).
class MediaScanner {
  MediaScanner(this.serial);
  final String serial;
  final _adb = Adb.instance;

  static const _fullProjection = [
    '_id', '_size', 'datetaken', 'date_modified', 'is_favorite', 'mime_type',
    'bucket_display_name', '_data'
  ];
  static const _basicProjection = [
    '_id', '_size', 'datetaken', 'date_modified', 'mime_type', 'bucket_display_name', '_data'
  ];

  Future<MediaScanResult> scan() async {
    final items = <MediaItem>[];
    for (final video in [false, true]) {
      final uri = 'content://media/external/${video ? 'video' : 'images'}/media';
      List<Map<String, String>>? rows;
      for (final proj in [_fullProjection, _basicProjection]) {
        try {
          rows = await _query(uri, proj);
          break;
        } on AdbException {
          continue;
        }
      }
      if (rows == null) {
        items.addAll(await _fallbackFind(video));
        continue;
      }
      for (final r in rows) {
        final path = r['_data'];
        if (path == null || path.isEmpty || path == 'NULL') continue;
        final size = int.tryParse(r['_size'] ?? '') ?? 0;
        final takenMs = int.tryParse(r['datetaken'] ?? '');
        final modS = int.tryParse(r['date_modified'] ?? '');
        final taken = takenMs != null && takenMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(takenMs)
            : DateTime.fromMillisecondsSinceEpoch((modS ?? 0) * 1000);
        var bucket = r['bucket_display_name'];
        if (bucket == null || bucket.isEmpty || bucket == 'NULL') {
          bucket = p.posix.basename(p.posix.dirname(path));
        }
        items.add(MediaItem(
          path: path,
          bucket: bucket,
          size: size,
          taken: taken,
          isVideo: video,
          favorite: r['is_favorite'] == '1',
          mime: r['mime_type'] ?? '',
        ));
      }
    }
    items.sort((a, b) => b.taken.compareTo(a.taken));
    return MediaScanResult(items);
  }

  Future<List<Map<String, String>>> _query(String uri, List<String> projection) async {
    final out = await _adb.shell(
        serial, 'content query --uri $uri --projection ${projection.join(':')}');
    if (out.contains('Error while accessing provider') ||
        out.contains('java.lang.') && !out.contains('Row:')) {
      throw AdbException(out.trim());
    }
    if (out.trim() == 'No result found.') return [];
    // Values may contain newlines; re-join continuation lines.
    final rawRows = <String>[];
    for (final line in out.split('\n')) {
      if (line.startsWith('Row: ')) {
        rawRows.add(line);
      } else if (rawRows.isNotEmpty && line.isNotEmpty) {
        rawRows[rawRows.length - 1] += '\n$line';
      }
    }
    return [for (final r in rawRows) parseContentRow(r, projection)];
  }

  /// When MediaStore cannot be queried, list typical camera folders.
  Future<List<MediaItem>> _fallbackFind(bool video) async {
    const dirs = '/sdcard/DCIM /sdcard/Pictures /sdcard/Movies';
    final out = await _adb.shell(serial,
        'find $dirs -type f ! -name ".*" -exec stat -c "%s|%Y|%n" {} + 2>/dev/null');
    final items = <MediaItem>[];
    const videoExt = {'.mp4', '.mov', '.3gp', '.mkv', '.webm', '.avi'};
    const imageExt = {'.jpg', '.jpeg', '.png', '.heic', '.heif', '.webp', '.gif', '.dng', '.bmp'};
    for (final line in out.split('\n')) {
      final parts = line.split('|');
      if (parts.length < 3) continue;
      final path = parts.sublist(2).join('|');
      final ext = p.posix.extension(path).toLowerCase();
      final isVid = videoExt.contains(ext);
      if (isVid != video || (!isVid && !imageExt.contains(ext))) continue;
      items.add(MediaItem(
        path: path,
        bucket: p.posix.basename(p.posix.dirname(path)),
        size: int.tryParse(parts[0]) ?? 0,
        taken: DateTime.fromMillisecondsSinceEpoch((int.tryParse(parts[1]) ?? 0) * 1000),
        isVideo: isVid,
        favorite: false,
        mime: ext == '.gif' ? 'image/gif' : '',
      ));
    }
    return items;
  }
}

/// Parses `Row: 3 k1=v1, k2=v2, ...` where keys are known and ordered.
Map<String, String> parseContentRow(String line, List<String> keys) {
  final m = RegExp(r'^Row: \d+ ').firstMatch(line);
  final out = <String, String>{};
  if (m == null) return out;
  var rest = line.substring(m.end);
  for (var i = 0; i < keys.length; i++) {
    final prefix = '${keys[i]}=';
    if (!rest.startsWith(prefix)) return out;
    rest = rest.substring(prefix.length);
    if (i == keys.length - 1) {
      out[keys[i]] = rest;
    } else {
      final sep = ', ${keys[i + 1]}=';
      final idx = rest.indexOf(sep);
      if (idx < 0) {
        out[keys[i]] = rest;
        return out;
      }
      out[keys[i]] = rest.substring(0, idx);
      rest = rest.substring(idx + 2);
    }
  }
  return out;
}

class BackupProgress {
  int totalFiles = 0;
  int doneFiles = 0;
  int skippedFiles = 0;
  int failedFiles = 0;
  int totalBytes = 0;
  int doneBytes = 0;
  String current = '';
  String phase = '';
  final List<String> errors = [];
  final Stopwatch watch = Stopwatch();

  double get fraction => totalBytes == 0 ? 0 : doneBytes / totalBytes;
  double get bytesPerSecond {
    final s = watch.elapsedMilliseconds / 1000;
    return s <= 0 ? 0 : doneBytes / s;
  }

  Duration? get eta {
    final bps = bytesPerSecond;
    if (bps <= 0) return null;
    return Duration(seconds: ((totalBytes - doneBytes) / bps).round());
  }
}

/// Copies media into a phone-like folder tree (names from [Layout], here Turkish):
///   `Fotoğraflar/Tümü`, `Fotoğraflar/Albümler/<albüm>`, `Fotoğraflar/Ortam Türleri/<tür>`
/// Album & type folders contain hard links to the files in "Tümü".
class MediaBackup {
  MediaBackup({
    required this.serial,
    required this.deviceRoot,
    required this.onProgress,
    this.layout = Layout.tr,
    this.concurrency = 4,
  });

  final String serial;
  final String deviceRoot; // <backup>/<device>
  final Layout layout;
  final void Function(BackupProgress) onProgress;
  final int concurrency;

  final progress = BackupProgress();
  final _running = <Process>{};
  bool _cancelled = false;

  String get photosRoot => layout.photosRoot(deviceRoot);
  String get allDir => layout.allDir(deviceRoot);
  File get _manifestFile => File(p.join(deviceRoot, '.xrecover', 'media.json'));

  void cancel() {
    _cancelled = true;
    for (final pr in _running) {
      pr.kill();
    }
  }

  Future<Map<String, dynamic>> _loadManifest() async {
    try {
      if (await _manifestFile.exists()) {
        return jsonDecode(await _manifestFile.readAsString()) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {};
  }

  Future<void> _saveManifest(Map<String, dynamic> m) async {
    await _manifestFile.parent.create(recursive: true);
    final tmp = File('${_manifestFile.path}.tmp');
    await tmp.writeAsString(jsonEncode(m));
    await tmp.rename(_manifestFile.path);
  }

  Future<BackupProgress> run(List<MediaItem> items,
      {void Function(int newFiles, int skipped)? onPlanned}) async {
    progress.watch.start();
    progress.phase = 'Hazırlanıyor';
    onProgress(progress);
    await Directory(allDir).create(recursive: true);

    // manifest: device path -> {"f": local name in Tümü, "s": size}
    final manifest = await _loadManifest();
    final usedNames = <String>{
      for (final v in manifest.values) ((v as Map)['f'] as String).toLowerCase()
    };
    final localName = <String, String>{};
    final todo = <MediaItem>[];

    for (final item in items) {
      final entry = manifest[item.path] as Map<String, dynamic>?;
      if (entry != null) {
        final f = File(p.join(allDir, entry['f'] as String));
        if (entry['s'] == item.size && f.existsSync() && f.lengthSync() == item.size) {
          localName[item.path] = entry['f'] as String;
          progress.skippedFiles++;
          continue;
        }
        localName[item.path] = entry['f'] as String;
      } else {
        localName[item.path] = _uniqueName(item.fileName, usedNames);
      }
      todo.add(item);
    }

    progress.totalFiles = todo.length;
    progress.totalBytes = todo.fold(0, (a, b) => a + b.size);
    onPlanned?.call(todo.length, progress.skippedFiles);
    progress.phase = 'Kopyalanıyor';
    onProgress(progress);

    var sinceSave = 0;
    final queue = List<MediaItem>.of(todo);
    Future<void> worker() async {
      while (queue.isNotEmpty && !_cancelled) {
        final item = queue.removeAt(0);
        final name = localName[item.path]!;
        progress.current = item.fileName;
        final ok = await _pull(item, p.join(allDir, name));
        if (ok) {
          progress.doneFiles++;
          manifest[item.path] = {
            'f': name,
            's': item.size,
            't': item.taken.millisecondsSinceEpoch,
            'v': item.isVideo,
          };
          if (++sinceSave >= 200) {
            sinceSave = 0;
            await _saveManifest(manifest);
          }
        } else if (!_cancelled) {
          progress.failedFiles++;
        }
        progress.doneBytes += item.size;
        onProgress(progress);
      }
    }

    await Future.wait([for (var i = 0; i < concurrency; i++) worker()]);
    await _saveManifest(manifest);

    if (!_cancelled) {
      progress.phase = 'Albümler düzenleniyor';
      progress.current = '';
      onProgress(progress);
      await _buildLinks(items, manifest);
      await _writeIndex(items, manifest);
    }
    progress.phase = _cancelled ? 'İptal edildi' : 'Tamamlandı';
    progress.watch.stop();
    onProgress(progress);
    return progress;
  }

  String _uniqueName(String name, Set<String> used) {
    final safe = safeName(name);
    var candidate = safe;
    var n = 2;
    final base = p.basenameWithoutExtension(safe);
    final ext = p.extension(safe);
    while (used.contains(candidate.toLowerCase())) {
      candidate = '$base ($n)$ext';
      n++;
    }
    used.add(candidate.toLowerCase());
    return candidate;
  }

  Future<bool> _pull(MediaItem item, String dest) async {
    final part = '$dest.part';
    try {
      final proc = await Adb.instance.start(['pull', '-a', item.path, part], serial: serial);
      _running.add(proc);
      final err = StringBuffer();
      proc.stderr.transform(const Utf8Decoder(allowMalformed: true)).listen(err.write);
      await proc.stdout.drain<void>();
      final code = await proc.exitCode;
      _running.remove(proc);
      if (code != 0) {
        if (!_cancelled) progress.errors.add('${item.path}: ${err.toString().trim()}');
        try {
          await File(part).delete();
        } catch (_) {}
        return false;
      }
      final f = File(part);
      final target = File(dest);
      if (await target.exists()) await target.delete();
      await f.rename(dest);
      try {
        await target.setLastModified(item.taken);
      } catch (_) {}
      return true;
    } catch (e) {
      progress.errors.add('${item.path}: $e');
      return false;
    }
  }

  Future<void> _buildLinks(List<MediaItem> items, Map<String, dynamic> manifest) async {
    final albumsDir = p.join(photosRoot, layout.albums);
    final typesDir = p.join(photosRoot, layout.mediaTypes);
    final albumNames = <String, String>{}; // bucket -> folder (case-insensitive unique)
    final usedAlbum = <String>{};
    for (final item in items) {
      final entry = manifest[item.path] as Map<String, dynamic>?;
      if (entry == null) continue;
      final src = p.join(allDir, entry['f'] as String);
      if (!File(src).existsSync()) continue;
      final folder = albumNames.putIfAbsent(item.bucket, () {
        var n = safeName(item.bucket);
        var c = n;
        var i = 2;
        while (usedAlbum.contains(c.toLowerCase())) {
          c = '$n ($i)';
          i++;
        }
        usedAlbum.add(c.toLowerCase());
        return c;
      });
      final fname = entry['f'] as String;
      await linkOrCopy(src, p.join(albumsDir, folder, fname));
      for (final type in item.mediaTypes) {
        await linkOrCopy(src, p.join(typesDir, layout.type(type), fname));
      }
    }
  }

  Future<void> _writeIndex(List<MediaItem> items, Map<String, dynamic> manifest) async {
    String esc(String s) => const HtmlEscape().convert(s);
    String url(String rel) => rel.split(p.separator).map(Uri.encodeComponent).join('/');
    final byAlbum = <String, List<MediaItem>>{};
    for (final i in items) {
      if (manifest.containsKey(i.path)) (byAlbum[i.bucket] ??= []).add(i);
    }
    final b = StringBuffer()
      ..writeln('<!doctype html><html lang="${layout.lang.code}"><head><meta charset="utf-8">')
      ..writeln('<meta name="viewport" content="width=device-width,initial-scale=1">')
      ..writeln('<title>${esc(layout.photos)} — X Recover</title><style>')
      ..writeln('body{font-family:"Segoe UI",system-ui,sans-serif;margin:0;background:#f5f6f8;color:#1b1b1f}')
      ..writeln('header{background:#0a63d8;color:#fff;padding:18px 24px}h1{margin:0;font-size:22px}')
      ..writeln('h2{margin:28px 24px 10px;font-size:17px}section{padding:0 24px}')
      ..writeln('.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(120px,1fr));gap:4px}')
      ..writeln('.g a{display:block;aspect-ratio:1;overflow:hidden;background:#dde;border-radius:4px;position:relative}')
      ..writeln('.g img,.g video{width:100%;height:100%;object-fit:cover}')
      ..writeln('.v::after{content:"▶";position:absolute;right:6px;bottom:4px;color:#fff;text-shadow:0 0 4px #000}')
      ..writeln('@media (prefers-color-scheme:dark){body{background:#17181b;color:#eee}.g a{background:#2a2b30}}')
      ..writeln('</style></head><body><header><h1>${esc(layout.photos)}</h1>')
      ..writeln('<div>${esc(translate('{n} öğe · {albums} albüm', layout.lang, {'n': manifest.length, 'albums': byAlbum.length}))}</div></header>');
    for (final e in byAlbum.entries) {
      b.writeln('<h2>${esc(e.key)} <small>(${e.value.length})</small></h2><section><div class="g">');
      for (final i in e.value) {
        final f = url(p.join(layout.all, (manifest[i.path] as Map)['f'] as String));
        if (i.isVideo) {
          b.writeln('<a class="v" href="$f"><video src="$f#t=0.5" preload="metadata" muted></video></a>');
        } else {
          b.writeln('<a href="$f"><img loading="lazy" src="$f" alt=""></a>');
        }
      }
      b.writeln('</div></section>');
    }
    b.writeln('</body></html>');
    await File(p.join(photosRoot, layout.galleryPage)).writeAsString(b.toString());
  }
}
