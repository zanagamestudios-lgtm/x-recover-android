import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:path/path.dart' as p;

import '../services/layout.dart';
import '../app_model.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../services/fs_utils.dart';
import 'common.dart';
import 'design.dart';
import 'gallery_page.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final model = AppModel.instance;

  @override
  void initState() {
    super.initState();
    model.refreshLibrary();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final item = model.galleryItem;
        if (item != null) return GalleryPage(item: item, onBack: model.closeGallery);
        final root = AppState.instance.backupRoot;
        final x = XColors.of(context);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          XHeader(
            title: t('Yedeklerim'),
            subtitle: root ?? t('Yedek klasörü seçilmedi'),
            trailing: [
              XIconButton(icon: FluentIcons.refresh, tooltip: t('Yenile'), onPressed: model.refreshLibrary),
              XButton(
                label: t('Klasör Seç…'),
                onPressed: () async {
                  await pickBackupRoot();
                  await model.refreshLibrary();
                },
              ),
            ],
          ),
          Expanded(
            child: PageBody(children: [
              if (model.backups.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 60),
                  child: Column(children: [
                    Icon(FluentIcons.inbox, size: 38, color: x.secondary),
                    const SizedBox(height: 10),
                    Text(t('Bu klasörde yedek yok'), style: xText(context, size: 14, weight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(t('Yedekle bölümünden ilk yedeğinizi alın.'), style: xText(context, color: x.secondary)),
                  ]),
                )
              else
                for (final b in model.backups) BackupRow(item: b),
            ]),
          ),
        ]);
      },
    );
  }
}

class BackupRow extends StatelessWidget {
  const BackupRow({super.key, required this.item});
  final BackupItem item;

  static String date(DateTime d) => fmtDateTime(d);

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final model = AppModel.instance;
    final counts = item.counts;
    final hasMedia = counts.containsKey('Fotoğraflar') || counts.containsKey('Videolar');
    // Keys are the Turkish category names stored in meta.json; labels are translated.
    final layout = Layout.read(item.path);
    final chips = <(String, IconData, String)>[
      if (counts.containsKey('Fotoğraflar')) ('Fotoğraflar', FluentIcons.photo2, layout.allDir(item.path)),
      if (counts.containsKey('Videolar'))
        ('Videolar', FluentIcons.video, p.join(layout.photosRoot(item.path), layout.mediaTypes, layout.type('Videolar'))),
      if (counts.containsKey('Uygulamalar')) ('Uygulamalar', FluentIcons.grid_view_medium, layout.appsDir(item.path)),
    ];
    return XCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: Theme.blue(context).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
            child: Icon(FluentIcons.cell_phone, size: 22, color: Theme.blue(context)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.deviceName, style: xText(context, size: 14, weight: FontWeight.w600)),
              Text(
                '${item.model} · Android ${item.android} · ${date(item.date)} · ${formatBytes(item.bytes)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: xText(context, size: 12.5, color: x.secondary),
              ),
            ]),
          ),
          if (hasMedia) ...[
            XButton(
                label: t('Galeri'), icon: FluentIcons.photo2, prominent: true, onPressed: () => model.openGallery(item)),
            const SizedBox(width: 8),
          ],
          if (File(p.join(item.path, 'index.html')).existsSync()) ...[
            XButton(
                label: t('Tümünü Görüntüle'),
                icon: FluentIcons.globe,
                onPressed: () => openPath(p.join(item.path, 'index.html'))),
            const SizedBox(width: 8),
          ],
          XIconButton(icon: FluentIcons.folder_open, tooltip: t('Gezginde göster'), onPressed: () => openPath(item.path)),
        ]),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in chips)
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => openPath(c.$3),
                  child: Container(
                    width: 170,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                        color: x.quaternary.withValues(alpha: x.quaternary.a * 0.9),
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(children: [
                      Icon(c.$2, size: 13, color: x.secondary),
                      const SizedBox(width: 6),
                      Expanded(child: Text(t(c.$1), style: xText(context, size: 12.5))),
                      Text(fmtInt(counts[c.$1]!), style: xText(context, size: 12.5, color: x.secondary)),
                    ]),
                  ),
                ),
              ),
          ]),
        ],
      ]),
    );
  }
}
