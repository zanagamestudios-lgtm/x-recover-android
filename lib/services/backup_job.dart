import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../l10n.dart';
import 'app_backup.dart';
import 'device_info.dart';
import 'fs_utils.dart';
import 'layout.dart';
import 'media_backup.dart';

class BackupSelection {
  bool photos = true;
  bool videos = true;
  bool apps = false;
  bool systemApps = false;
  bool html = true;

  bool get anything => photos || videos || apps;

  Map<String, dynamic> toJson() =>
      {'photos': photos, 'videos': videos, 'apps': apps, 'systemApps': systemApps, 'html': html};

  void load(Map<String, dynamic>? j) {
    if (j == null) return;
    photos = j['photos'] as bool? ?? photos;
    videos = j['videos'] as bool? ?? videos;
    apps = j['apps'] as bool? ?? apps;
    systemApps = j['systemApps'] as bool? ?? systemApps;
    html = j['html'] as bool? ?? html;
  }
}

enum JobState { idle, running, finished, failed, cancelled }

/// The one backup that can run at a time; observed by the sidebar mini
/// progress and the Yedekle page.
class BackupJob extends ChangeNotifier {
  BackupJob._();
  static final BackupJob instance = BackupJob._();

  JobState state = JobState.idle;
  String phase = '';
  String detail = '';
  double? fraction;
  int total = 0;
  int completed = 0;
  int bytes = 0;
  double speed = 0;
  Duration? eta;
  final List<String> logLines = [];
  String? resultFolder;
  String? error;
  DateTime? started;
  Duration elapsed = Duration.zero;

  bool get isRunning => state == JobState.running;

  bool _cancel = false;
  MediaBackup? _media;
  Process? _proc;
  final _samples = <(int, int)>[]; // (ms, bytes)
  final _clock = Stopwatch();
  Timer? _notifyTimer;
  bool _dirty = false;

  void log(String line) {
    final t = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    logLines.add('${two(t.hour)}:${two(t.minute)}:${two(t.second)}  $line');
    if (logLines.length > 2000) logLines.removeRange(0, 500);
    _changed();
  }

  void _changed() {
    _dirty = true;
  }

  void _sample() {
    final ms = _clock.elapsedMilliseconds;
    _samples.add((ms, bytes));
    while (_samples.length > 2 && ms - _samples.first.$1 > 4000) {
      _samples.removeAt(0);
    }
    if (_samples.length >= 2) {
      final dt = (_samples.last.$1 - _samples.first.$1) / 1000;
      speed = dt > 0 ? (_samples.last.$2 - _samples.first.$2) / dt : 0;
    }
  }

  void cancel() {
    if (!isRunning) return;
    _cancel = true;
    _media?.cancel();
    _proc?.kill();
    log(t('İptal istendi…'));
  }

  Future<void> start({
    required String serial,
    required DeviceInfo info,
    required String deviceRoot,
    required BackupSelection sel,
  }) async {
    if (isRunning) return;
    state = JobState.running;
    _cancel = false;
    phase = t('Hazırlanıyor…');
    detail = '';
    fraction = null;
    total = completed = bytes = 0;
    speed = 0;
    eta = null;
    error = null;
    resultFolder = null;
    logLines.clear();
    _samples.clear();
    started = DateTime.now();
    _clock
      ..reset()
      ..start();
    _notifyTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _sample();
      elapsed = _clock.elapsed;
      if (_dirty) {
        _dirty = false;
        notifyListeners();
      }
    });
    notifyListeners();
    preventSleep(true);

    try {
      await Directory(deviceRoot).create(recursive: true);
      final layout = await Layout.forBackup(deviceRoot);
      log(t('Hedef: {path} ({device})', {'path': deviceRoot, 'device': info.displayName}));
      var mediaDone = 0;

      if (sel.photos || sel.videos) {
        phase = t('Galeri okunuyor…');
        _changed();
        final scan = await MediaScanner(serial).scan();
        final items = scan.items.where((i) => i.isVideo ? sel.videos : sel.photos).toList();
        final albums = {for (final i in items) i.bucket}.length;
        log(t('Kitaplıkta {photos} fotoğraf, {videos} video ({albums} albüm).', {
          'photos': items.where((i) => !i.isVideo).length,
          'videos': items.where((i) => i.isVideo).length,
          'albums': albums,
        }));
        if (_cancel) throw _Cancelled();

        phase = t('Fotoğraf ve videolar kopyalanıyor…');
        _changed();
        final mb = MediaBackup(
          serial: serial,
          deviceRoot: deviceRoot,
          layout: layout,
          onProgress: (pr) {
            total = pr.totalFiles;
            completed = pr.doneFiles + pr.failedFiles;
            bytes = pr.doneBytes;
            fraction = pr.totalBytes == 0 ? null : pr.doneBytes / pr.totalBytes;
            detail = pr.current;
            if (pr.phase == 'Albümler düzenleniyor') phase = t('Albümler düzenleniyor…');
            final bps = speed;
            eta = bps > 0 ? Duration(seconds: ((pr.totalBytes - pr.doneBytes) / bps).round()) : null;
            _changed();
          },
        );
        _media = mb;
        var announced = false;
        final pr = await mb.run(items, onPlanned: (newFiles, skipped) {
          if (announced) return;
          announced = true;
          log(newFiles == 0
              ? t('Yeni fotoğraf veya video yok ({skipped} dosya zaten yedekli).', {'skipped': skipped})
              : t('{n} yeni dosya kopyalanacak, {skipped} dosya zaten yedekli.', {'n': newFiles, 'skipped': skipped}));
        });
        _media = null;
        mediaDone = pr.doneFiles;
        for (final e in pr.errors.take(50)) {
          log(t('Hata: {error}', {'error': e}));
        }
        if (_cancel) throw _Cancelled();
        log(t('Fotoğraf ve videolar tamam: {n} yeni dosya, {size}.', {'n': pr.doneFiles, 'size': formatBytes(pr.doneBytes)}));
        final secs = pr.watch.elapsedMilliseconds / 1000;
        if (pr.doneBytes > 500 * 1024 * 1024 && secs > 0) {
          final mbps = pr.doneBytes / 1e6 / secs;
          if (mbps < 48) {
            log(t(_slowUsbHint, {'speed': mbps.round()}));
          }
        }
      }

      if (sel.apps) {
        phase = t('Uygulamalar okunuyor…');
        fraction = null;
        detail = '';
        _changed();
        final svc = AppService(serial);
        final apps = await svc.list(includeSystem: sel.systemApps);
        log(t('{n} uygulama bulundu.', {'n': apps.length}));
        phase = t('Uygulamalar yedekleniyor…');
        total = apps.length;
        completed = 0;
        final base = bytes;
        var appBytes = 0;
        for (final a in apps) {
          if (_cancel) throw _Cancelled();
          detail = a.package;
          _changed();
          final ok = await svc.backup(a, deviceRoot, onProcess: (pr) => _proc = pr);
          _proc = null;
          if (!ok && !_cancel) log(t('Hata: {package} yedeklenemedi.', {'package': a.package}));
          appBytes += a.appSize ?? 0;
          completed++;
          bytes = base + appBytes;
          fraction = completed / total;
          _changed();
        }
        log(t('Uygulamalar tamam: {n} APK paketi.', {'n': completed}));
      }

      phase = t('Özet yazılıyor…');
      _changed();
      await writeMeta(deviceRoot, info, html: sel.html);
      resultFolder = deviceRoot;
      state = JobState.finished;
      phase = t('Yedekleme tamamlandı');
      log(t('Bitti. {n} yeni fotoğraf/video, toplam {size} aktarıldı.', {'n': mediaDone, 'size': formatBytes(bytes)}));
    } on _Cancelled {
      state = JobState.cancelled;
      phase = t('Yedekleme iptal edildi');
      log(t('İptal edildi. Kopyalananlar korundu.'));
    } catch (e) {
      state = JobState.failed;
      error = e.toString();
      phase = t('Yedekleme tamamlanamadı');
      log(t('Hata: {error}', {'error': e}));
    } finally {
      preventSleep(false);
      _clock.stop();
      elapsed = _clock.elapsed;
      _notifyTimer?.cancel();
      _media = null;
      notifyListeners();
    }
  }

  /// Writes `.xrecover/meta.json` and the `index.html` overview page.
  static Future<void> writeMeta(String deviceRoot, DeviceInfo info, {bool html = true}) async {
    var photos = 0, videos = 0, mediaBytes = 0;
    try {
      final m = jsonDecode(await File(p.join(deviceRoot, '.xrecover', 'media.json')).readAsString())
          as Map<String, dynamic>;
      for (final e in m.values) {
        final entry = e as Map<String, dynamic>;
        final isVideo = entry['v'] as bool? ??
            const {'.mp4', '.mov', '.3gp', '.mkv', '.webm'}
                .contains(p.extension(entry['f'] as String).toLowerCase());
        if (isVideo) {
          videos++;
        } else {
          photos++;
        }
        mediaBytes += (entry['s'] as num).toInt();
      }
    } catch (_) {}

    final apps = <Map<String, dynamic>>[];
    var appBytes = 0;
    final layout = Layout.read(deviceRoot);
    final appsDir = Directory(layout.appsDir(deviceRoot));
    if (await appsDir.exists()) {
      await for (final d in appsDir.list()) {
        if (d is! Directory || d.path.endsWith('.part')) continue;
        try {
          final j = jsonDecode(await File(p.join(d.path, layout.appInfoFile)).readAsString())
              as Map<String, dynamic>;
          var size = 0;
          for (final f in (j['files'] as List).cast<String>()) {
            size += await File(p.join(d.path, f)).length();
          }
          j['size'] = size;
          appBytes += size;
          apps.add(j);
        } catch (_) {}
      }
    }
    apps.sort((a, b) => (b['size'] as int).compareTo(a['size'] as int));

    final meta = {
      'deviceName': info.displayName,
      'model': info.modelLine,
      'android': info.androidVersion,
      'serial': info.serial,
      'date': DateTime.now().toIso8601String(),
      'bytes': mediaBytes + appBytes,
      'counts': {
        if (photos > 0) 'Fotoğraflar': photos,
        if (videos > 0) 'Videolar': videos,
        if (apps.isNotEmpty) 'Uygulamalar': apps.length,
      },
    };
    final dir = Directory(p.join(deviceRoot, '.xrecover'));
    await dir.create(recursive: true);
    await File(p.join(dir.path, 'meta.json'))
        .writeAsString(const JsonEncoder.withIndent('  ').convert(meta));
    if (html) await _writeIndex(deviceRoot, meta, apps, layout);
  }

  static Future<void> _writeIndex(
      String root, Map<String, dynamic> meta, List<Map<String, dynamic>> apps, Layout layout) async {
    String esc(Object? s) => const HtmlEscape().convert('${s ?? ''}');
    String tl(String key) => esc(translate(key, layout.lang));
    String url(String s) => Uri.encodeComponent(s);
    final counts = meta['counts'] as Map<String, dynamic>;
    final b = StringBuffer()
      ..writeln('<!doctype html><html lang="${layout.lang.code}"><head><meta charset="utf-8">')
      ..writeln('<meta name="viewport" content="width=device-width,initial-scale=1">')
      ..writeln('<title>${esc(meta['deviceName'])} — X Recover</title><style>')
      ..writeln(':root{color-scheme:light dark}body{font-family:"Segoe UI",system-ui,sans-serif;margin:0;background:#f5f5f7;color:#1d1d1f}')
      ..writeln('header{background:linear-gradient(135deg,#0d6bfa,#33c7e0);color:#fff;padding:28px 32px}')
      ..writeln('h1{margin:0 0 4px;font-size:26px}main{max-width:1040px;margin:0 auto;padding:24px 28px}')
      ..writeln('.cards{display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));gap:14px}')
      ..writeln('.card{background:#fff;border:1px solid #0000001a;border-radius:16px;padding:18px;text-decoration:none;color:inherit}')
      ..writeln('.card b{font-size:28px;display:block}table{width:100%;border-collapse:collapse;margin-top:12px;background:#fff;border-radius:12px;overflow:hidden}')
      ..writeln('td,th{padding:8px 12px;text-align:left;border-bottom:1px solid #0000000f;font-size:14px}th{background:#00000008}')
      ..writeln('@media (prefers-color-scheme:dark){body{background:#2b2b2b;color:#f2f2f2}.card,table{background:#323234;border-color:#ffffff24}td,th{border-color:#ffffff14}}')
      ..writeln('</style></head><body><header>')
      ..writeln('<h1>${esc(meta['deviceName'])}</h1>')
      ..writeln('<div>${esc(meta['model'])} · Android ${esc(meta['android'])} · ${esc((meta['date'] as String).substring(0, 16).replaceFirst('T', ' '))}</div>')
      ..writeln('</header><main><div class="cards">');
    if (counts.containsKey('Fotoğraflar') || counts.containsKey('Videolar')) {
      b.writeln('<a class="card" href="${url(layout.photos)}/${url(layout.galleryPage)}"><b>${(counts['Fotoğraflar'] ?? 0) + (counts['Videolar'] ?? 0)}</b>${tl('Fotoğraf ve video')}</a>');
    }
    if (apps.isNotEmpty) b.writeln('<a class="card" href="#apps"><b>${apps.length}</b>${tl('Uygulama (APK)')}</a>');
    b.writeln('</div>');
    if (apps.isNotEmpty) {
      b.writeln('<h2 id="apps">${tl('Uygulamalar')}</h2><table><tr><th>${tl('Paket')}</th><th>${tl('Sürüm kodu')}</th>'
          '<th>${tl('Boyut')}</th><th>${tl('Dosyalar')}</th></tr>');
      for (final a in apps) {
        final files = (a['files'] as List).cast<String>();
        final links = files
            .map((f) => '<a href="${url(layout.apps)}/${url(a['package'] as String)}/${url(f)}">${esc(f)}</a>')
            .join(' ');
        b.writeln('<tr><td>${esc(a['package'])}</td><td>${esc(a['versionCode'])}</td><td>${formatBytes(a['size'] as int)}</td><td>$links</td></tr>');
      }
      b.writeln('</table>');
    }
    b.writeln('</main></body></html>');
    await File(p.join(root, 'index.html')).writeAsString(b.toString());
  }
}

class _Cancelled implements Exception {}

// ignore: lines_longer_than_80_chars
const _slowUsbHint = 'Ortalama hız {speed} MB/sn: bu, USB 2.0 bağlantının sınırı (~40 MB/sn). Telefon USB 3 destekliyorsa USB 3 (5/10 Gbps) kablo ve bilgisayarın USB 3 / USB-C portu daha hızlıdır.';
