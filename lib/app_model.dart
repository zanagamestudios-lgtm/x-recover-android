import 'dart:convert';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:path/path.dart' as p;

import 'app_state.dart';
import 'demo.dart';
import 'l10n.dart';
import 'services/backup_job.dart';
import 'services/platform.dart';

enum AppSection {
  overview('Genel Bakış', 'Cihaz', FluentIcons.cell_phone),
  apps('Uygulamalar', 'Cihaz', FluentIcons.grid_view_medium),
  backup('Yedekle', 'Yedekleme', FluentIcons.download),
  library('Yedeklerim', 'Yedekleme', FluentIcons.fabric_folder_fill),
  restore('Geri Yükle', 'Yedekleme', FluentIcons.upload);

  const AppSection(this._title, this._group, this.icon);
  final String _title;
  final String _group;
  final IconData icon;

  String get title => t(_title);
  String get group => t(_group);

  /// Untranslated group key ('Cihaz' / 'Yedekleme').
  String get groupKey => _group;
}

class BackupItem {
  BackupItem(this.path, this.meta);
  final String path;
  final Map<String, dynamic> meta;

  String get deviceName => meta['deviceName'] as String? ?? p.basename(path);
  String get model => meta['model'] as String? ?? '';
  String get android => meta['android'] as String? ?? '';
  DateTime get date => DateTime.tryParse(meta['date'] as String? ?? '') ?? DateTime(2000);
  int get bytes => (meta['bytes'] as num?)?.toInt() ?? 0;
  Map<String, int> get counts =>
      (meta['counts'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, (v as num).toInt()));
}

/// UI-level state: selected section, backup options, library of backups.
class AppModel extends ChangeNotifier {
  AppModel._();
  static final AppModel instance = AppModel._();

  AppSection section = AppSection.overview;
  BackupItem? galleryItem;
  final selection = BackupSelection();
  bool autoBackup = false;
  List<BackupItem> backups = [];
  final _autoDone = <String>{};
  Settings? _settings;

  Future<void> init() async {
    if (Demo.enabled) {
      // Sample data only; the user's saved settings are not read or written.
      section = Demo.section ?? section;
      if (Demo.page == 'progress') Demo.fakeRunningJob();
      backups = Demo.backups();
      notifyListeners();
      return;
    }
    _settings = await Settings.load();
    autoBackup = _settings!.getString('autoBackup') == 'true';
    try {
      final s = _settings!.getString('selection');
      if (s != null) selection.load(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {}
    AppState.instance.addListener(_onDevice);
    await refreshLibrary();
  }

  void go(AppSection s) {
    section = s;
    galleryItem = null;
    notifyListeners();
  }

  void openGallery(BackupItem item) {
    section = AppSection.library;
    galleryItem = item;
    notifyListeners();
  }

  void closeGallery() {
    galleryItem = null;
    notifyListeners();
  }

  Future<void> setAutoBackup(bool v) async {
    autoBackup = v;
    await _settings?.setString('autoBackup', '$v');
    notifyListeners();
  }

  Future<void> saveSelection() async {
    await _settings?.setString('selection', jsonEncode(selection.toJson()));
    notifyListeners();
  }

  Future<void> refreshLibrary() async {
    if (Demo.enabled) return;
    final root = AppState.instance.backupRoot;
    final list = <BackupItem>[];
    if (root != null && Directory(root).existsSync()) {
      for (final d in Directory(root).listSync().whereType<Directory>()) {
        final f = File(p.join(d.path, '.xrecover', 'meta.json'));
        if (!f.existsSync()) continue;
        try {
          list.add(BackupItem(d.path, jsonDecode(f.readAsStringSync()) as Map<String, dynamic>));
        } catch (_) {}
      }
    }
    list.sort((a, b) => b.date.compareTo(a.date));
    backups = list;
    notifyListeners();
  }

  /// Starts a backup of the selected phone with the current selection.
  Future<void> startBackup() async {
    final st = AppState.instance;
    final info = st.info;
    final root = st.deviceRoot;
    if (info == null || root == null || !selection.anything) return;
    section = AppSection.backup;
    notifyListeners();
    await BackupJob.instance.start(
        serial: st.selectedSerial!, info: info, deviceRoot: root, sel: selection);
    await refreshLibrary();
  }

  void _onDevice() {
    final st = AppState.instance;
    final info = st.info;
    if (!autoBackup || info == null || BackupJob.instance.isRunning) return;
    if (_autoDone.add(info.serial)) startBackup();
  }
}
