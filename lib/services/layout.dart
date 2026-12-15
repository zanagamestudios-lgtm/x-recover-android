import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../l10n.dart';

/// Folder and file names inside one device's backup folder.
///
/// They are chosen in the UI language when the device folder is first
/// created, then kept in `.xrecover/layout.json`, so later (incremental)
/// backups keep using the same folders even if the UI language changes.
/// Backups made before this file existed are Turkish.
class Layout {
  const Layout._(this.lang);
  final Lang lang;

  static const tr = Layout._(Lang.tr);

  /// Fixed on purpose (not the UI translation tables): changing a name here
  /// would break existing backups.
  static const _names = <String, (String, String)>{
    'Fotoğraflar': ('Photos', 'Wêne'),
    'Tümü': ('All', 'Hemû'),
    'Albümler': ('Albums', 'Albûm'),
    'Ortam Türleri': ('Media Types', 'Cureyên Medyayê'),
    'Uygulamalar': ('Apps', 'Sepan'),
    'bilgi': ('info', 'agahî'),
    'Videolar': ('Videos', 'Vîdeo'),
    'Ekran Görüntüleri': ('Screenshots', 'Wêneyên Dîmenderê'),
    'Ekran Kayıtları': ('Screen Recordings', 'Tomarên Dîmenderê'),
    'Favoriler': ('Favorites', 'Bijare'),
    'Hareketli (GIF)': ('Animated (GIF)', 'Livok (GIF)'),
  };

  String _n(String turkish) {
    final e = _names[turkish];
    if (e == null || lang == Lang.tr) return turkish;
    return lang == Lang.en ? e.$1 : e.$2;
  }

  /// Media root: `Fotoğraflar` / `Photos` / `Wêne`.
  String get photos => _n('Fotoğraflar');
  String get all => _n('Tümü');
  String get albums => _n('Albümler');
  String get mediaTypes => _n('Ortam Türleri');
  String get apps => _n('Uygulamalar');
  String get appInfoFile => '${_n('bilgi')}.json';
  String get galleryPage => '${_n('Fotoğraflar')}.html';

  /// Media type folder name for the Turkish type name (e.g. 'Videolar').
  String type(String turkish) => _n(turkish);

  static const typeKeys = [
    'Fotoğraflar', 'Videolar', 'Ekran Görüntüleri', 'Ekran Kayıtları', 'Favoriler', 'Hareketli (GIF)'
  ];

  /// The Turkish type name of a media type folder of this layout, if it is one.
  String? typeKeyOf(String folder) {
    for (final k in typeKeys) {
      if (type(k) == folder) return k;
    }
    return null;
  }

  String photosRoot(String deviceRoot) => p.join(deviceRoot, photos);
  String allDir(String deviceRoot) => p.join(deviceRoot, photos, all);
  String albumsDir(String deviceRoot) => p.join(deviceRoot, photos, albums);
  String appsDir(String deviceRoot) => p.join(deviceRoot, apps);

  /// The app info JSON inside one backed-up app folder, whatever its layout.
  static File? appInfoIn(String appDir) {
    for (final n in ['bilgi', 'info', 'agahî']) {
      final f = File(p.join(appDir, '$n.json'));
      if (f.existsSync()) return f;
    }
    return null;
  }

  static File _file(String deviceRoot) => File(p.join(deviceRoot, '.xrecover', 'layout.json'));

  /// The layout of an existing backup (Turkish when it has no layout file).
  static Layout read(String deviceRoot) {
    try {
      final f = _file(deviceRoot);
      if (f.existsSync()) {
        final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        final l = Lang.fromCode(j['lang'] as String?);
        if (l != null) return Layout._(l);
      }
    } catch (_) {}
    return tr;
  }

  /// The layout to back up into [deviceRoot]: the stored one, Turkish for an
  /// older backup, otherwise the current UI language (and it is stored).
  static Future<Layout> forBackup(String deviceRoot) async {
    final f = _file(deviceRoot);
    if (f.existsSync()) return read(deviceRoot);
    final hasOldBackup = File(p.join(deviceRoot, '.xrecover', 'media.json')).existsSync() ||
        Directory(p.join(deviceRoot, 'Fotoğraflar')).existsSync() ||
        Directory(p.join(deviceRoot, 'Uygulamalar')).existsSync();
    final layout = hasOldBackup ? tr : Layout._(currentLang);
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode({'lang': layout.lang.code}));
    return layout;
  }
}
