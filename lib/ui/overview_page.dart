import 'dart:ui' show ImageFilter;

import 'package:fluent_ui/fluent_ui.dart';

import '../app_model.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../services/device_info.dart';
import '../services/fs_utils.dart';
import 'design.dart';
import 'library_page.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppState.instance;
    final model = AppModel.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([st, model]),
      builder: (context, _) {
        final info = st.connected ? st.info : null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          XHeader(
              title: t('Genel Bakış'),
              subtitle: info != null ? t('Bağlı: {name}', {'name': info.displayName}) : t('Cihaz bekleniyor')),
          Expanded(
            child: PageBody(children: [
              if (info != null) DeviceHero(info: info) else const EmptyHero(),
              LayoutBuilder(builder: (context, c) {
                final cols = ((c.maxWidth + 14) / 214).floor().clamp(1, 4);
                final w = (c.maxWidth - 14 * (cols - 1)) / cols;
                return Wrap(spacing: 14, runSpacing: 14, children: [
                  for (final a in [
                    (FluentIcons.download, Theme.blue(context), t('Yedekle'),
                        t('Fotoğraf, video ve uygulamaları bilgisayarda açılan klasörlere aktarın.'), AppSection.backup),
                    (FluentIcons.fabric_folder_fill, Theme.indigo(context), t('Yedeklerim'),
                        t('Önceki yedekleri galeride ve tarayıcıda görüntüleyin.'), AppSection.library),
                    (FluentIcons.grid_view_medium, Theme.orange(context), t('Uygulamalar'),
                        t('Yüklü uygulamaları, sürümlerini ve kapladıkları alanı görün.'), AppSection.apps),
                    (FluentIcons.upload, Theme.green(context), t('Geri Yükle'),
                        t('Fotoğraf, video ve uygulamaları telefona geri gönderin.'), AppSection.restore),
                  ])
                    SizedBox(
                      width: w,
                      child: ActionCard(
                          icon: a.$1, tint: a.$2, title: a.$3, text: a.$4, onTap: () => model.go(a.$5)),
                    ),
                ]);
              }),
              if (model.backups.isNotEmpty)
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(t('Son yedek'), style: xText(context, size: 17, weight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  BackupRow(item: model.backups.first),
                ]),
            ]),
          ),
        ]);
      },
    );
  }
}

class DeviceHero extends StatelessWidget {
  const DeviceHero({super.key, required this.info});
  final DeviceInfo info;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final model = AppModel.instance;
    final level = info.batteryLevel ?? 0;
    return Container(
      decoration: BoxDecoration(
        color: x.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: x.stroke),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(
          right: -70,
          top: -170,
          child: Opacity(
            opacity: 0.22,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: Container(
                  width: 300, height: 300, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Theme.brand)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(26),
          child: Row(children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                gradient: Theme.brand,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: Theme.blue(context).withValues(alpha: 0.3), blurRadius: 24, offset: const Offset(0, 5))],
              ),
              child: const Icon(FluentIcons.cell_phone, size: 48, color: Colors.white),
            ),
            const SizedBox(width: 30),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(info.displayName, style: xText(context, size: 30, weight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(info.modelLine, style: xText(context, size: 16, color: x.secondary)),
                  Tag('Android ${info.androidVersion}'),
                  if (info.securityPatch.isNotEmpty) Tag(t('Yama {patch}', {'patch': info.securityPatch}), tint: Theme.gray(context)),
                ]),
                const SizedBox(height: 16),
                Wrap(spacing: 12, runSpacing: 10, children: [
                  RingGauge(
                    title: t('Depolama'),
                    value: (info.storageTotal ?? 0) > 0 ? (info.storageUsed ?? 0) / info.storageTotal! : 0,
                    caption: t('{size} boş', {'size': formatBytes(info.storageFree)}),
                    tint: Theme.blue(context),
                  ),
                  RingGauge(
                    title: t('Pil'),
                    value: level / 100,
                    caption: info.charging ? t('Şarj oluyor') : fmtPercent(level),
                    tint: level < 20 ? Theme.red(context) : Theme.green(context),
                  ),
                  if (info.ramTotal != null && info.ramFree != null)
                    RingGauge(
                      title: t('Bellek'),
                      value: 1 - info.ramFree! / info.ramTotal!,
                      caption: '${formatBytes(info.ramTotal)} RAM',
                      tint: Theme.pink(context),
                    ),
                ]),
                const SizedBox(height: 16),
                Wrap(spacing: 10, children: [
                  XButton(
                      label: t('Şimdi Yedekle'),
                      icon: FluentIcons.download,
                      prominent: true,
                      large: true,
                      onPressed: () => model.go(AppSection.backup)),
                  XButton(
                      label: t('Uygulamalar'),
                      icon: FluentIcons.grid_view_medium,
                      large: true,
                      onPressed: () => model.go(AppSection.apps)),
                ]),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class EmptyHero extends StatefulWidget {
  const EmptyHero({super.key});

  @override
  State<EmptyHero> createState() => _EmptyHeroState();
}

class _EmptyHeroState extends State<EmptyHero> {
  bool guide = false;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: AppState.instance, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final x = XColors.of(context);
    final unauthorized = AppState.instance.selected != null;
    Widget step(int n, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 15,
            height: 15,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: x.secondary, shape: BoxShape.circle),
            child: Text('$n', style: xText(context, size: 9.5, weight: FontWeight.w700, color: x.card)),
          ),
          const SizedBox(width: 6),
          Text(label, style: xText(context, size: 12.5, color: x.secondary)),
        ]);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: x.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: x.stroke)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Opacity(opacity: 0.6, child: PhoneFrame(icon: FluentIcons.usb, width: 100)),
          const SizedBox(width: 28),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(unauthorized ? t('Telefonda izin verin') : t('Android telefonunuzu bağlayın'),
                  style: xText(context, size: 26, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                unauthorized
                    ? t('Telefonun ekranını açın ve “USB hata ayıklamasına izin verilsin mi?” penceresinde “Bu bilgisayara her zaman izin ver”i işaretleyip “İzin ver”e dokunun.')
                    : t('USB kablosuyla bağlayın. Telefonda USB hata ayıklaması açık olmalı; ilk bağlantıda “İzin ver”e dokunmanız gerekir. Cihaz bilgileri, canlı ekran ve yedekleme hemen hazır olur.'),
                style: xText(context, size: 13, color: x.secondary),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 18, runSpacing: 6, children: [
                step(1, t('USB hata ayıklaması açık')),
                step(2, t('Kablo takılı')),
                step(3, t('İzin onayı')),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        Disclosure(
          title: t('USB hata ayıklaması nasıl açılır?'),
          expanded: guide,
          onChanged: (v) => setState(() => guide = v),
          child: Padding(
            padding: const EdgeInsets.only(top: 10, left: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, s) in [
                t('Ayarlar › Telefon hakkında (bazı telefonlarda Yazılım bilgileri) › “Yapım numarası”na 7 kez dokunun. “Artık geliştiricisiniz” mesajı görünür.'),
                t('Ayarlar › Sistem › Geliştirici seçenekleri (Samsung: Ayarlar’ın en altında) › “USB hata ayıklaması”nı açın.'),
                t('Veri aktarabilen bir USB kablosuyla bilgisayara bağlayın. Bildirim çıkarsa “Dosya aktarımı”nı seçin.'),
                t('Telefonda çıkan “USB hata ayıklamasına izin verilsin mi?” penceresinde “İzin ver”e dokunun.'),
              ].indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Theme.blue(context), shape: BoxShape.circle),
                      child: Text('${i + 1}',
                          style: xText(context, size: 11, weight: FontWeight.w700, color: Colors.white)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s, style: xText(context, size: 12.5))),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class ActionCard extends StatefulWidget {
  const ActionCard({super.key, required this.icon, required this.tint, required this.title, required this.text, required this.onTap});
  final IconData icon;
  final Color tint;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  State<ActionCard> createState() => _ActionCardState();
}

class _ActionCardState extends State<ActionCard> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: hover ? 1.015 : 1,
          duration: const Duration(milliseconds: 150),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 160),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: x.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: hover ? widget.tint.withValues(alpha: 0.6) : x.stroke),
              boxShadow: hover
                  ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 20, offset: Offset(0, 4))]
                  : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconTile(icon: widget.icon, tint: widget.tint),
              const SizedBox(height: 10),
              Text(widget.title, style: xText(context, size: 14, weight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(widget.text, style: xText(context, size: 12.5, color: x.secondary)),
            ]),
          ),
        ),
      ),
    );
  }
}
