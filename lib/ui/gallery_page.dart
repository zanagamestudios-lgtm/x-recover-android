import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:path/path.dart' as p;

import '../app_model.dart';
import '../l10n.dart';
import '../services/layout.dart';
import 'common.dart';
import 'design.dart';

class MediaGroup {
  MediaGroup(this.section, this.folder, this.dir, this.files, {this.typeKey});
  final String section; // Turkish key: Kitaplık / Albümler / Ortam Türleri
  final String folder; // folder name on disk (album names stay as the phone shows them)
  final String dir;
  final List<File> files;
  final String? typeKey; // Turkish media type ('Videolar', …) or 'Tümü'
  String get id => '$section/$folder';

  /// Name shown in the UI language.
  String get title => typeKey != null ? t(typeKey!) : folder;
}

const _imageExt = {'.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp'};
const _videoExt = {'.mp4', '.mov', '.3gp', '.mkv', '.webm', '.avi', '.m4v'};

List<MediaGroup> loadGroups(String backupPath) {
  final layout = Layout.read(backupPath);
  final photos = layout.photosRoot(backupPath);
  List<File> filesIn(String dir) {
    final d = Directory(dir);
    if (!d.existsSync()) return [];
    final list = d.listSync().whereType<File>().where((f) {
      final e = p.extension(f.path).toLowerCase();
      return !f.path.endsWith('.part') && (_imageExt.contains(e) || _videoExt.contains(e) || e == '.heic' || e == '.dng');
    }).toList();
    final times = {for (final f in list) f.path: f.statSync().modified};
    list.sort((a, b) => times[b.path]!.compareTo(times[a.path]!));
    return list;
  }

  final groups = <MediaGroup>[];
  final all = filesIn(layout.allDir(backupPath));
  if (all.isNotEmpty) {
    groups.add(MediaGroup('Kitaplık', layout.all, layout.allDir(backupPath), all, typeKey: 'Tümü'));
  }
  for (final (sec, folder) in [('Albümler', layout.albums), ('Ortam Türleri', layout.mediaTypes)]) {
    final d = Directory(p.join(photos, folder));
    if (!d.existsSync()) continue;
    final dirs = d.listSync().whereType<Directory>().toList()
      ..sort((a, b) => p.basename(a.path).toLowerCase().compareTo(p.basename(b.path).toLowerCase()));
    for (final sub in dirs) {
      final f = filesIn(sub.path);
      final name = p.basename(sub.path);
      if (f.isNotEmpty) {
        groups.add(MediaGroup(sec, name, sub.path, f,
            typeKey: sec == 'Ortam Türleri' ? layout.typeKeyOf(name) : null));
      }
    }
  }
  return groups;
}

class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key, required this.item, required this.onBack});
  final BackupItem item;
  final VoidCallback onBack;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  List<MediaGroup>? groups;
  String current = '';
  double size = 130;
  String? selected;

  @override
  void initState() {
    super.initState();
    Future(() => loadGroups(widget.item.path)).then((g) {
      if (mounted) setState(() => groups = g);
    });
  }

  MediaGroup? get group {
    final g = groups;
    if (g == null || g.isEmpty) return null;
    return g.firstWhere((e) => e.id == current, orElse: () => g.first);
  }

  @override
  Widget build(BuildContext context) {
    final g = group;
    final x = XColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      XHeader(
        title: widget.item.deviceName,
        subtitle: g == null ? t('Fotoğraflar') : t('{title} · {n} öğe', {'title': g.title, 'n': g.files.length}),
        onBack: widget.onBack,
        trailing: [
          SizedBox(
            width: 120,
            child: Tooltip(
              message: t('Küçük resim boyutu'),
              child: Slider(value: size, min: 80, max: 260, onChanged: (v) => setState(() => size = v)),
            ),
          ),
          if (g != null) XIconButton(icon: FluentIcons.folder_open, tooltip: t('Gezginde aç'), onPressed: () => openPath(g.dir)),
        ],
      ),
      Expanded(
        child: groups == null
            ? const Center(child: ProgressRing())
            : groups!.isEmpty
                ? EmptyState(icon: FluentIcons.photo2, title: t('Bu yedekte fotoğraf yok'))
                : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(
                      width: 230,
                      decoration: BoxDecoration(color: x.sidebar, border: Border(right: BorderSide(color: x.separator))),
                      child: _albumList(context),
                    ),
                    Expanded(child: _grid(context, g!)),
                  ]),
      ),
    ]);
  }

  IconData _icon(MediaGroup g) => switch (g.typeKey) {
        'Tümü' => FluentIcons.photo2,
        'Favoriler' => FluentIcons.heart,
        'Videolar' => FluentIcons.video,
        'Fotoğraflar' => FluentIcons.photo2,
        'Ekran Görüntüleri' => FluentIcons.camera,
        'Ekran Kayıtları' => FluentIcons.record2,
        'Hareketli (GIF)' => FluentIcons.photo2,
        _ => FluentIcons.folder,
      };

  Widget _albumList(BuildContext context) {
    final x = XColors.of(context);
    final items = <Widget>[];
    for (final sec in const ['Kitaplık', 'Albümler', 'Ortam Türleri']) {
      final gs = groups!.where((g) => g.section == sec).toList();
      if (gs.isEmpty) continue;
      items.add(Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
        child: Text(t(sec), style: xText(context, size: 11, weight: FontWeight.w600, color: x.secondary)),
      ));
      for (final g in gs) {
        final sel = g.id == (group?.id);
        items.add(MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => setState(() {
              current = g.id;
              selected = null;
            }),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                  color: sel ? Theme.blue(context) : null, borderRadius: BorderRadius.circular(6)),
              child: Row(children: [
                Icon(_icon(g), size: 13, color: sel ? Colors.white : Theme.blue(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(g.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: xText(context, size: 12.5, color: sel ? Colors.white : x.primary)),
                ),
                Text('${g.files.length}',
                    style: xText(context, size: 11.5, color: sel ? const Color(0xB3FFFFFF) : x.secondary)),
              ]),
            ),
          ),
        ));
      }
    }
    return ListView(children: items);
  }

  Widget _grid(BuildContext context, MediaGroup g) {
    return LayoutBuilder(builder: (context, c) {
      final cols = ((c.maxWidth - 12) / (size + 4)).floor().clamp(1, 50);
      final dpr = MediaQuery.of(context).devicePixelRatio;
      return GridView.builder(
        key: PageStorageKey(g.id),
        padding: const EdgeInsets.all(6),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols, mainAxisSpacing: 4, crossAxisSpacing: 4),
        itemCount: g.files.length,
        itemBuilder: (context, i) {
          final f = g.files[i];
          return _Thumb(
            file: f,
            selected: selected == f.path,
            cacheSize: (size * dpr * 1.2).round(),
            onTap: () => setState(() => selected = f.path),
            onOpen: () => openPath(f.path),
          );
        },
      );
    });
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.file, required this.selected, required this.cacheSize, required this.onTap, required this.onOpen});
  final File file;
  final bool selected;
  final int cacheSize;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final ext = p.extension(file.path).toLowerCase();
    final isVideo = _videoExt.contains(ext);
    final isImage = _imageExt.contains(ext);
    return Tooltip(
      message: p.basename(file.path),
      child: GestureDetector(
        onTap: onTap,
        onDoubleTap: onOpen,
        child: Container(
          decoration: BoxDecoration(
            color: x.quaternary,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: selected ? Theme.blue(context) : const Color(0x00000000), width: 3),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            if (isImage)
              Image.file(file,
                  fit: BoxFit.cover,
                  cacheWidth: cacheSize,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox()),
            if (!isImage)
              Center(
                child: Icon(isVideo ? FluentIcons.video : FluentIcons.photo2, size: 26, color: x.tertiary),
              ),
            if (isVideo)
              const Positioned(
                left: 6,
                bottom: 6,
                child: Icon(FluentIcons.play_solid, size: 14, color: Colors.white,
                    shadows: [Shadow(blurRadius: 3, color: Color(0x99000000))]),
              ),
          ]),
        ),
      ),
    );
  }
}
