import 'package:fluent_ui/fluent_ui.dart';
import 'package:path/path.dart' as p;

import '../app_model.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../services/backup_job.dart';
import '../services/fs_utils.dart';
import 'common.dart';
import 'design.dart';

class BackupPage extends StatelessWidget {
  const BackupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppState.instance;
    final model = AppModel.instance;
    final job = BackupJob.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([st, model, job]),
      builder: (context, _) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          XHeader(
            title: t('Yedekle'),
            subtitle: job.isRunning ? job.phase : t('Okunabilir, artımlı yedek'),
            trailing: [
              Tooltip(
                message: t('Telefon her bağlandığında seçili içerikler otomatik yedeklenir.'),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(t('Bağlanınca otomatik yedekle'), style: xText(context, size: 12.5)),
                  const SizedBox(width: 8),
                  ToggleSwitch(checked: model.autoBackup, onChanged: model.setAutoBackup),
                ]),
              ),
            ],
          ),
          Expanded(
            child: PageBody(children: [
              const _Destination(),
              if (job.isRunning)
                const ProgressPanel()
              else ...[
                if (job.state != JobState.idle) const ResultPanel(),
                const _Categories(),
                const _Options(),
                const _StartBar(),
              ],
            ]),
          ),
        ]);
      },
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AppState.instance, AppModel.instance, BackupJob.instance]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final st = AppState.instance;
    final x = XColors.of(context);
    final root = st.backupRoot;
    final running = BackupJob.instance.isRunning;
    final last = AppModel.instance.backups.isEmpty ? null : AppModel.instance.backups.first;
    return XCard(
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
              color: Theme.blue(context).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
          child: Icon(FluentIcons.hard_drive, size: 24, color: Theme.blue(context)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('Yedek klasörü'), style: xText(context, size: 14, weight: FontWeight.w600)),
            const SizedBox(height: 2),
            if (root != null) ...[
              Text(root, maxLines: 1, overflow: TextOverflow.ellipsis, style: xText(context, size: 12.5, color: x.secondary)),
              Text(
                [
                  if (freeSpace(root) != null) t('{size} boş alan', {'size': formatBytes(freeSpace(root))}),
                  if (last != null) t('son yedek {ago}', {'ago': _ago(last.date)}),
                ].join(' · '),
                style: xText(context, size: 11, color: x.tertiary),
              ),
            ] else
              Text(t('Henüz seçilmedi. Büyük yedekler için harici veya geniş bir disk önerilir.'),
                  style: xText(context, size: 12.5, color: Theme.orange(context))),
          ]),
        ),
        if (root != null) ...[
          XIconButton(icon: FluentIcons.open_in_new_window, tooltip: t('Gezginde aç'), onPressed: () => openFolder(root)),
          const SizedBox(width: 8),
        ],
        XButton(
          label: root == null ? t('Klasör Seç…') : t('Değiştir…'),
          onPressed: running
              ? null
              : () async {
                  await pickBackupRoot();
                  await AppModel.instance.refreshLibrary();
                },
        ),
      ]),
    );
  }

  static String _ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return t('az önce');
    if (diff.inHours < 1) return t('{n} dk önce', {'n': diff.inMinutes});
    if (diff.inDays < 1) return t('{n} saat önce', {'n': diff.inHours});
    return t('{n} gün önce', {'n': diff.inDays});
  }
}

class _Categories extends StatelessWidget {
  const _Categories();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AppState.instance, AppModel.instance, BackupJob.instance]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final model = AppModel.instance;
    final s = model.selection;
    void set(void Function() f) {
      f();
      model.saveSelection();
    }

    final tiles = [
      (FluentIcons.photo2, Theme.orange(context), t('Fotoğraflar'), t('Albümlerle, telefondaki gibi'), s.photos,
          () => set(() => s.photos = !s.photos)),
      (FluentIcons.video, Theme.pink(context), t('Videolar'), t('Telefondaki albümlerle'), s.videos,
          () => set(() => s.videos = !s.videos)),
      (FluentIcons.grid_view_medium, Theme.indigo(context), t('Uygulamalar'), t('APK dosyaları (split dahil)'), s.apps,
          () => set(() => s.apps = !s.apps)),
    ];
    final soon = [
      (FluentIcons.contact, Theme.gray(context), t('Kişiler'), t('Yakında')),
      (FluentIcons.message, Theme.green(context), t('Mesajlar'), t('Yakında')),
      (FluentIcons.phone, Theme.green(context), t('Arama Geçmişi'), t('Yakında')),
      (FluentIcons.chat, const Color(0xFF26BF66), 'WhatsApp', t('Yakında')),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Text(t('Neler yedeklensin?'), style: xText(context, size: 17, weight: FontWeight.w600)),
        const Spacer(),
        XButton(label: t('Tümünü Seç'), link: true, onPressed: () => set(() => s.photos = s.videos = s.apps = true)),
        const SizedBox(width: 12),
        XButton(label: t('Hiçbiri'), link: true, onPressed: () => set(() => s.photos = s.videos = s.apps = false)),
      ]),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, c) {
        final cols = ((c.maxWidth + 12) / 212).floor().clamp(1, 4);
        final w = (c.maxWidth - 12 * (cols - 1)) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final e in tiles)
            SizedBox(
                width: w,
                child: CategoryTile(icon: e.$1, tint: e.$2, title: e.$3, subtitle: e.$4, on: e.$5, onTap: e.$6)),
          for (final e in soon)
            SizedBox(
              width: w,
              child: Opacity(
                opacity: 0.45,
                child: CategoryTile(icon: e.$1, tint: e.$2, title: e.$3, subtitle: e.$4, on: false, onTap: null),
              ),
            ),
        ]);
      }),
    ]);
  }
}

class CategoryTile extends StatelessWidget {
  const CategoryTile(
      {super.key, required this.icon, required this.tint, required this.title, required this.subtitle, required this.on, this.onTap});
  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final accent = Theme.blue(context);
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: x.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? accent.withValues(alpha: 0.55) : x.stroke, width: on ? 1.5 : 1),
          ),
          child: Row(children: [
            IconTile(icon: icon, tint: tint, size: 36, radius: 9),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: xText(context, size: 13, weight: FontWeight.w600)),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: xText(context, size: 11, color: x.secondary)),
              ]),
            ),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? accent : null,
                border: on ? null : Border.all(color: x.secondary.withValues(alpha: 0.5), width: 1.5),
              ),
              child: on ? const Icon(FluentIcons.check_mark, size: 11, color: Colors.white) : null,
            ),
          ]),
        ),
      ),
    );
  }
}

class _Options extends StatelessWidget {
  const _Options();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AppState.instance, AppModel.instance, BackupJob.instance]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final model = AppModel.instance;
    final s = model.selection;
    final x = XColors.of(context);
    Widget check(String label, bool v, void Function(bool) set, {bool enabled = true}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Checkbox(
            checked: v,
            content: Text(label, style: xText(context, size: 13)),
            onChanged: enabled
                ? (nv) {
                    set(nv ?? false);
                    model.saveSelection();
                  }
                : null,
          ),
        );
    return XCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('Seçenekler'), style: xText(context, size: 14, weight: FontWeight.w600)),
        const SizedBox(height: 10),
        check(t('Göz atmak için HTML sayfaları oluştur (index.html, Fotoğraflar.html)'), s.html, (v) => s.html = v),
        check(t('Sistem uygulamalarının APK dosyalarını da yedekle'), s.systemApps, (v) => s.systemApps = v,
            enabled: s.apps),
        const SizedBox(height: 2),
        Text(
          t('Yalnızca yeni dosyalar kopyalanır. Fotoğraf ve videolar telefondaki gibi Tümü, Albümler ve Ortam Türleri klasörlerine aktarılır; albüm klasörleri ek yer kaplamaz.'),
          style: xText(context, size: 11, color: x.secondary),
        ),
      ]),
    );
  }
}

class _StartBar extends StatelessWidget {
  const _StartBar();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AppState.instance, AppModel.instance, BackupJob.instance]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final st = AppState.instance;
    final model = AppModel.instance;
    final x = XColors.of(context);
    final ready = st.connected && st.info != null;
    final canStart = ready && st.backupRoot != null && model.selection.anything;
    final text = !ready
        ? t('Önce telefonu bağlayın.')
        : st.backupRoot == null
            ? t('Önce yedek klasörünü seçin.')
            : t('{name} hazır.', {'name': st.info!.displayName});
    return Row(children: [
      Expanded(child: Text(text, style: xText(context, size: 13, color: x.secondary))),
      XButton(
        label: t('Yedeklemeyi Başlat'),
        icon: FluentIcons.download,
        prominent: true,
        large: true,
        onPressed: canStart ? model.startBackup : null,
      ),
    ]);
  }
}

class ProgressPanel extends StatefulWidget {
  const ProgressPanel({super.key});

  @override
  State<ProgressPanel> createState() => _ProgressPanelState();
}

class _ProgressPanelState extends State<ProgressPanel> {
  bool showLog = true;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AppState.instance, AppModel.instance, BackupJob.instance]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final job = BackupJob.instance;
    final x = XColors.of(context);
    return XCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const SizedBox(width: 16, height: 16, child: ProgressRing(strokeWidth: 2)),
          const SizedBox(width: 10),
          Expanded(child: Text(job.phase, style: xText(context, size: 17, weight: FontWeight.w600))),
          XButton(label: t('İptal'), destructive: true, onPressed: job.cancel),
        ]),
        if (job.detail.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(job.detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: xText(context, color: x.secondary)),
        ],
        const SizedBox(height: 16),
        XProgress(value: job.fraction, height: 7),
        const SizedBox(height: 16),
        Row(children: [
          Metric(title: t('İlerleme'), value: job.fraction == null ? '—' : fmtPercent((job.fraction! * 100).floor())),
          const SizedBox(width: 12),
          Metric(title: t('Öğe'), value: job.total > 0 ? '${fmtInt(job.completed)} / ${fmtInt(job.total)}' : '—'),
          const SizedBox(width: 12),
          Metric(title: t('Aktarılan'), value: formatBytes(job.bytes)),
          const SizedBox(width: 12),
          Metric(title: t('Hız'), value: job.speed > 0 ? t('{size}/sn', {'size': formatBytes(job.speed)}) : '—'),
          const SizedBox(width: 12),
          Metric(title: t('Kalan süre'), value: job.eta == null ? '—' : formatDuration(job.eta!)),
        ]),
        const SizedBox(height: 16),
        Text(t('Yedekleme sürerken telefonu çıkarmayın. Bilgisayar uyku moduna geçmez.'), style: xText(context, size: 11, color: x.secondary)),
        const SizedBox(height: 16),
        LogView(lines: job.logLines, expanded: showLog, onChanged: (v) => setState(() => showLog = v)),
      ]),
    );
  }
}

class ResultPanel extends StatefulWidget {
  const ResultPanel({super.key});

  @override
  State<ResultPanel> createState() => _ResultPanelState();
}

class _ResultPanelState extends State<ResultPanel> {
  bool showLog = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([AppState.instance, AppModel.instance, BackupJob.instance]),
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final job = BackupJob.instance;
    final x = XColors.of(context);
    final (icon, color, title) = switch (job.state) {
      JobState.finished => (FluentIcons.completed_solid, Theme.green(context), t('Yedekleme tamamlandı')),
      JobState.failed => (FluentIcons.warning, Theme.red(context), t('Yedekleme tamamlanamadı')),
      _ => (FluentIcons.cancel, x.secondary, t('Yedekleme iptal edildi')),
    };
    final folder = job.resultFolder;
    return XCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(title, style: xText(context, size: 17, weight: FontWeight.w600, color: color)),
        ]),
        const SizedBox(height: 8),
        if (job.state == JobState.finished)
          Text(t('{size} aktarıldı · {time} sürdü.', {'size': formatBytes(job.bytes), 'time': formatDuration(job.elapsed)}),
              style: xText(context, color: x.secondary))
        else if (job.state == JobState.failed)
          SelectableText(job.error ?? '', style: xText(context))
        else
          Text(t('O ana kadar kopyalananlar korundu; bir sonraki yedek kaldığı yerden devam eder.'),
              style: xText(context, color: x.secondary)),
        if (folder != null) ...[
          const SizedBox(height: 12),
          Row(children: [
            XButton(
              label: t('Yedeği Görüntüle'),
              icon: FluentIcons.globe,
              prominent: true,
              onPressed: () => openPath(p.join(folder, 'index.html')),
            ),
            const SizedBox(width: 10),
            XButton(label: t('Gezginde Göster'), icon: FluentIcons.folder_open, onPressed: () => openFolder(folder)),
          ]),
        ],
        const SizedBox(height: 12),
        LogView(lines: job.logLines, expanded: showLog, onChanged: (v) => setState(() => showLog = v)),
      ]),
    );
  }
}

class LogView extends StatelessWidget {
  const LogView({super.key, required this.lines, required this.expanded, required this.onChanged});
  final List<String> lines;
  final bool expanded;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Disclosure(
      title: t('Ayrıntılı kayıt'),
      expanded: expanded,
      onChanged: onChanged,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        height: 150,
        decoration: BoxDecoration(
            color: x.quaternary.withValues(alpha: x.quaternary.a * 0.75), borderRadius: BorderRadius.circular(8)),
        child: ListView.builder(
          reverse: true,
          padding: const EdgeInsets.all(8),
          itemCount: lines.length,
          itemBuilder: (context, i) => SelectableText(lines[lines.length - 1 - i],
              style: xText(context, size: 11, mono: true)),
        ),
      ),
    );
  }
}
