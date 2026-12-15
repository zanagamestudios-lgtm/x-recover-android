import 'dart:convert';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:path/path.dart' as p;

import '../app_model.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../services/layout.dart';
import '../services/fs_utils.dart';
import '../services/restore.dart';
import 'design.dart';

class RestorePage extends StatefulWidget {
  const RestorePage({super.key});

  @override
  State<RestorePage> createState() => _RestorePageState();
}

class _RestorePageState extends State<RestorePage> {
  final model = AppModel.instance;
  final st = AppState.instance;
  BackupItem? backup;
  List<(String, String, int)> albums = []; // name, dir, count
  List<(String, String, int)> apps = []; // package, dir, size
  final chosenAlbums = <String>{};
  final chosenApps = <String>{};
  bool albumsOpen = true;
  bool appsOpen = false;
  bool running = false;
  RestoreService? service;
  final log = <String>[];
  bool showLog = true;
  double? progress;

  @override
  void initState() {
    super.initState();
    model.refreshLibrary().then((_) {
      if (mounted && backup == null && model.backups.isNotEmpty) _select(model.backups.first);
    });
  }

  void _select(BackupItem b) {
    final a = <(String, String, int)>[];
    final layout = Layout.read(b.path);
    final albumsDir = Directory(layout.albumsDir(b.path));
    if (albumsDir.existsSync()) {
      for (final d in albumsDir.listSync().whereType<Directory>()) {
        final n = d.listSync().whereType<File>().length;
        if (n > 0) a.add((p.basename(d.path), d.path, n));
      }
    }
    a.sort((x, y) => y.$3.compareTo(x.$3));
    final ap = <(String, String, int)>[];
    final appsDir = Directory(layout.appsDir(b.path));
    if (appsDir.existsSync()) {
      for (final d in appsDir.listSync().whereType<Directory>()) {
        final info = Layout.appInfoIn(d.path);
        if (info == null) continue;
        try {
          final j = jsonDecode(info.readAsStringSync()) as Map<String, dynamic>;
          var size = 0;
          for (final f in (j['files'] as List).cast<String>()) {
            final file = File(p.join(d.path, f));
            if (file.existsSync()) size += file.lengthSync();
          }
          ap.add((j['package'] as String, d.path, size));
        } catch (_) {}
      }
    }
    ap.sort((x, y) => x.$1.compareTo(y.$1));
    setState(() {
      backup = b;
      albums = a;
      apps = ap;
      chosenAlbums.clear();
      chosenApps.clear();
    });
  }

  Future<void> _run() async {
    final serial = st.selectedSerial;
    if (serial == null) return;
    final svc = RestoreService(serial, log: (l) {
      if (mounted) setState(() => log.add(l));
    });
    final albumDirs = albums.where((a) => chosenAlbums.contains(a.$1)).map((a) => a.$2).toList();
    final appDirs = apps.where((a) => chosenApps.contains(a.$1)).map((a) => a.$2).toList();
    final total = albumDirs.length + appDirs.length;
    var done = 0;
    setState(() {
      running = true;
      service = svc;
      log.clear();
      progress = 0;
    });
    try {
      if (albumDirs.isNotEmpty) {
        await svc.pushAlbums(albumDirs, (d, _) => setState(() => progress = (done + d) / total));
        done += albumDirs.length;
      }
      for (final dir in appDirs) {
        if (svc.cancelled) break;
        await svc.installApp(dir);
        done++;
        setState(() => progress = done / total);
      }
      setState(() => log.add(svc.cancelled ? t('İptal edildi.') : t('Bitti.')));
    } catch (e) {
      setState(() => log.add(t('Hata: {e}', {'e': e})));
    } finally {
      if (mounted) {
        setState(() {
          running = false;
          service = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([model, st]),
      builder: (context, _) {
        final x = XColors.of(context);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          XHeader(title: t('Geri Yükle'), subtitle: t('USB ile telefondaki Galeri’ye ve uygulamalara')),
          Expanded(
            child: PageBody(children: [
              _explainer(context),
              if (model.backups.isEmpty)
                XCard(child: Text(t('Önce bir yedek alın veya yedek klasörünü seçin.'), style: xText(context, color: x.secondary)))
              else ...[
                _picker(context),
                if (backup != null) ...[
                  if (albums.isNotEmpty) _albumsCard(context),
                  if (apps.isNotEmpty) _appsCard(context),
                  if (albums.isEmpty && apps.isEmpty)
                    XCard(child: Text(t('Bu yedekte geri yüklenecek içerik yok.'), style: xText(context, color: x.secondary))),
                  if (running || log.isNotEmpty) _progressCard(context),
                  _bar(context),
                ],
              ],
            ]),
          ),
        ]);
      },
    );
  }

  Widget _explainer(BuildContext context) {
    final x = XColors.of(context);
    final g = Theme.green(context);
    return XCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: g.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
          child: Icon(FluentIcons.usb, size: 24, color: g),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('Doğru yere geri yükleme'), style: xText(context, size: 14, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(style: xText(context, size: 12.5, color: x.secondary), children: [
                TextSpan(text: t('Seçtiğiniz albümler USB ile telefona kopyalanır ve ')),
                TextSpan(text: t('Galeri'), style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: t('’de “X Recover” altında albüm olarak, orijinal tarihleriyle görünür. Uygulamalar ')),
                const TextSpan(text: 'APK', style: TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: t(' dosyasından yeniden yüklenir (uygulama verisi hariç).')),
              ]),
            ),
            const SizedBox(height: 4),
            Text(t('Telefonda zaten olan fotoğraflar tekrar gönderilirse çift görünür; yalnızca eksik albümleri seçin.'),
                style: xText(context, size: 11, color: x.tertiary)),
          ]),
        ),
      ]),
    );
  }

  Widget _picker(BuildContext context) {
    return Row(children: [
      Text(t('Yedek'), style: xText(context, size: 14, weight: FontWeight.w600)),
      const SizedBox(width: 12),
      SizedBox(
        width: 420,
        child: ComboBox<String>(
          isExpanded: true,
          value: backup?.path,
          items: [
            for (final b in model.backups)
              ComboBoxItem(value: b.path, child: Text('${b.deviceName} — ${fmtDateTime(b.date)}')),
          ],
          onChanged: running
              ? null
              : (v) {
                  final b = model.backups.where((e) => e.path == v).firstOrNull;
                  if (b != null) _select(b);
                },
        ),
      ),
    ]);
  }

  Widget _checklistCard(
    BuildContext context, {
    required String title,
    required bool open,
    required ValueChanged<bool> onOpen,
    required List<(String, String, int)> items,
    required Set<String> chosen,
    required String Function((String, String, int)) trailing,
  }) {
    final x = XColors.of(context);
    return XCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Disclosure(
              title: t('{title} ({n}/{total} seçili)', {'title': title, 'n': chosen.length, 'total': items.length}),
              titleSize: 14,
              expanded: open,
              onChanged: onOpen,
              child: const SizedBox(),
            ),
          ),
          XButton(label: t('Tümü'), link: true, onPressed: running ? null : () => setState(() => chosen.addAll(items.map((e) => e.$1)))),
          const SizedBox(width: 12),
          XButton(label: t('Hiçbiri'), link: true, onPressed: running ? null : () => setState(chosen.clear)),
        ]),
        if (open) ...[
          const SizedBox(height: 8),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(
                  child: Checkbox(
                    checked: chosen.contains(it.$1),
                    content: Text(it.$1, style: xText(context)),
                    onChanged: running ? null : (v) => setState(() => v == true ? chosen.add(it.$1) : chosen.remove(it.$1)),
                  ),
                ),
                Text(trailing(it), style: xText(context, size: 12, color: x.secondary)),
              ]),
            ),
        ],
      ]),
    );
  }

  Widget _albumsCard(BuildContext context) => _checklistCard(
        context,
        title: t('Fotoğraf ve video albümleri'),
        open: albumsOpen,
        onOpen: (v) => setState(() => albumsOpen = v),
        items: albums,
        chosen: chosenAlbums,
        trailing: (a) => t('{n} öğe', {'n': a.$3}),
      );

  Widget _appsCard(BuildContext context) => _checklistCard(
        context,
        title: t('Uygulamalar (APK)'),
        open: appsOpen,
        onOpen: (v) => setState(() => appsOpen = v),
        items: apps,
        chosen: chosenApps,
        trailing: (a) => formatBytes(a.$3),
      );

  Widget _progressCard(BuildContext context) {
    final x = XColors.of(context);
    return XCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (running) ...[
            const SizedBox(width: 16, height: 16, child: ProgressRing(strokeWidth: 2)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(running ? t('Telefona gönderiliyor…') : t('Geri yükleme'),
                style: xText(context, size: 17, weight: FontWeight.w600)),
          ),
          if (running) XButton(label: t('İptal'), destructive: true, onPressed: service?.cancel),
        ]),
        const SizedBox(height: 12),
        XProgress(value: progress, height: 6),
        const SizedBox(height: 12),
        Disclosure(
          title: t('Ayrıntılı kayıt'),
          expanded: showLog,
          onChanged: (v) => setState(() => showLog = v),
          child: Container(
            margin: const EdgeInsets.only(top: 8),
            height: 130,
            decoration: BoxDecoration(color: x.quaternary, borderRadius: BorderRadius.circular(8)),
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(8),
              itemCount: log.length,
              itemBuilder: (context, i) =>
                  SelectableText(log[log.length - 1 - i], style: xText(context, size: 11, mono: true)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _bar(BuildContext context) {
    final x = XColors.of(context);
    final ready = st.connected && st.info != null;
    final n = chosenAlbums.length + chosenApps.length;
    return Row(children: [
      Expanded(
        child: Text(
          !ready
              ? t('Önce telefonu bağlayın.')
              : (n == 0 ? t('Gönderilecek albüm veya uygulama seçin.') : t('{name} hazır.', {'name': st.info!.displayName})),
          style: xText(context, color: x.secondary),
        ),
      ),
      XButton(
        label: t('Telefona Gönder'),
        icon: FluentIcons.upload,
        prominent: true,
        large: true,
        onPressed: ready && n > 0 && !running ? _run : null,
      ),
    ]);
  }
}
