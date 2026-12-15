import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'app_model.dart';
import 'l10n.dart';
import 'services/adb.dart';
import 'services/app_backup.dart';
import 'services/backup_job.dart';
import 'services/device_info.dart';
import 'services/live_screen.dart';
import 'services/scrcpy.dart';

/// Demo mode: `XRecoverAndroid.exe --demo [--page=apps] [--theme=dark]
/// [--lang=en] [--phone=screen.png] [--shot=out.png]`.
///
/// Shows the app with sample data and no phone attached, used to take the
/// README screenshots. `--shot` saves the window content as PNG and exits.
abstract final class Demo {
  static bool enabled = false;
  static String? page;
  static String? theme;
  static String? phoneImage;
  static String? shot;
  static String? lang;

  static const serial = 'DEMO0000XR';

  /// Sample backup folder, named in the UI language.
  static String get root => switch (currentLang) {
        Lang.tr => r'C:\Yedekler',
        Lang.en => r'C:\Backups',
        Lang.ku => r'C:\Paskopi',
      };

  static void parse(List<String> args) {
    String? value(String name) {
      for (final a in args) {
        if (a.startsWith('--$name=')) return a.substring(name.length + 3);
      }
      return null;
    }

    enabled = args.contains('--demo');
    page = value('page');
    theme = value('theme');
    phoneImage = value('phone');
    shot = value('shot');
    lang = value('lang');
  }

  /// Fixed free space so screenshots never show the real disk.
  static const freeBytes = 1200 * 1000 * 1000 * 1000;

  static List<AdbDevice> devices() => [AdbDevice(serial, DeviceState.device, 'Galaxy S24 Ultra')];

  static DeviceInfo info() => DeviceInfo(
        serial: serial,
        manufacturer: 'samsung',
        model: 'SM-S928B',
        marketName: 'Galaxy S24 Ultra',
        androidVersion: '15',
        sdk: 35,
        batteryLevel: 82,
        charging: true,
        batteryHealth: 2,
        batteryTemp: 31.5,
        storageTotal: 512 * 1000 * 1000 * 1000,
        storageFree: 287 * 1000 * 1000 * 1000,
        ramTotal: 12 * 1024 * 1024 * 1024,
        ramFree: 5 * 1024 * 1024 * 1024,
        deviceCode: 'e3q',
        build: 'AP3A.240905.015.A2',
        securityPatch: '2026-11-01',
        platform: 'pineapple',
        wifiIp: '192.168.1.42',
      );

  static List<AppInfo> apps() {
    const mb = 1024 * 1024;
    final rows = <(String, int, int, int)>[
      ('org.telegram.messenger', 182, 2140, 610),
      ('com.spotify.music', 146, 1480, 320),
      ('org.mozilla.firefox', 268, 410, 190),
      ('com.duolingo', 171, 260, 88),
      ('com.whatsapp', 94, 3820, 260),
      ('com.instagram.android', 312, 640, 410),
      ('com.google.android.youtube', 236, 180, 220),
      ('com.microsoft.office.outlook', 205, 84, 40),
      ('com.google.android.apps.maps', 189, 62, 140),
      ('com.discord', 160, 58, 95),
      ('com.nextcloud.client', 64, 42, 8),
      ('org.wikipedia', 38, 30, 14),
      ('com.termux', 12, 26, 1),
      ('net.osmand', 92, 22, 6),
      ('org.fdroid.fdroid', 14, 9, 3),
    ];
    final list = [
      for (final (pkg, app, data, cache) in rows)
        AppInfo(
          package: pkg,
          apkPath: '/data/app/$pkg/base.apk',
          versionCode: 100000 + pkg.length * 7919 % 90000,
          system: false,
          appSize: app * mb,
          dataSize: data * mb,
          cacheSize: cache * mb,
        ),
    ];
    return list..sort((a, b) => b.totalSize!.compareTo(a.totalSize!));
  }

  static List<BackupItem> backups() {
    final now = DateTime.now();
    BackupItem item(String name, String model, String android, int daysAgo, int gb, Map<String, int> counts) =>
        BackupItem('$root\\$name', {
          'deviceName': name,
          'model': model,
          'android': android,
          'date': now.subtract(Duration(days: daysAgo, hours: 3)).toIso8601String(),
          'bytes': gb * 1000 * 1000 * 1000,
          'counts': counts,
        });
    return [
      item('Galaxy S24 Ultra', 'Samsung SM-S928B', '15', 0, 74,
          {'Fotoğraflar': 12480, 'Videolar': 860, 'Uygulamalar': 52}),
      item('Pixel 8', 'Google Pixel 8', '15', 21, 38, {'Fotoğraflar': 6420, 'Videolar': 318}),
      item('OnePlus 12', 'OnePlus CPH2581', '14', 96, 24,
          {'Fotoğraflar': 4180, 'Videolar': 205, 'Uygulamalar': 37}),
    ];
  }

  /// A backup in progress, for the "Yedekle" screenshot.
  static void fakeRunningJob() {
    final j = BackupJob.instance;
    j.state = JobState.running;
    j.phase = t('Fotoğraf ve videolar kopyalanıyor…');
    j.detail = '20250614_183205.jpg';
    j.total = 13340;
    j.completed = 8271;
    j.fraction = j.completed / j.total;
    j.bytes = 46 * 1000 * 1000 * 1000;
    j.speed = 39.6 * 1000 * 1000;
    j.eta = const Duration(minutes: 16, seconds: 40);
    j.elapsed = const Duration(minutes: 26, seconds: 12);
    j.started = DateTime.now().subtract(j.elapsed);
    j.logLines.addAll([
      '14:02:11  ${t('Hedef: {path} ({device})', {'path': '$root\\Galaxy S24 Ultra (DEMO0000XR)', 'device': 'Galaxy S24 Ultra'})}',
      '14:02:14  ${t('Kitaplıkta {photos} fotoğraf, {videos} video ({albums} albüm).', {'photos': 12480, 'videos': 860, 'albums': 24})}',
      '14:02:14  ${t('{n} yeni dosya kopyalanacak, {skipped} dosya zaten yedekli.', {'n': 13340, 'skipped': 0})}',
    ]);
  }

  /// Shows [phoneImage] as the live screen.
  static Future<void> showPhone() async {
    final path = phoneImage;
    if (path == null || !File(path).existsSync()) return;
    final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
    final frame = await codec.getNextFrame();
    LiveScreen.instance.showStill(ScrcpyClient(serial), frame.image);
  }

  /// Saves the content under [key] as PNG to [shot] and exits.
  static Future<void> capture(GlobalKey key) async {
    final out = shot;
    if (out == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final view = ui.PlatformDispatcher.instance.views.first;
    final image = await boundary.toImage(pixelRatio: view.devicePixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(out).writeAsBytes(data!.buffer.asUint8List());
    exit(0);
  }

  static AppSection? get section => switch (page) {
        'apps' => AppSection.apps,
        'backup' || 'progress' => AppSection.backup,
        'library' => AppSection.library,
        'restore' => AppSection.restore,
        'overview' => AppSection.overview,
        _ => null,
      };
}
