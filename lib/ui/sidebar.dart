import 'dart:async';

import 'package:flutter/services.dart';
import 'package:fluent_ui/fluent_ui.dart';

import '../app_model.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../services/adb.dart';
import '../services/backup_job.dart';
import '../services/device_info.dart';
import '../services/fs_utils.dart';
import '../services/live_screen.dart';
import '../services/window_channel.dart';
import 'common.dart';
import 'design.dart';
import 'live_surface.dart';

class Sidebar extends StatelessWidget {
  const Sidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppState.instance;
    final model = AppModel.instance;
    final x = XColors.of(context);
    return Container(
      color: x.sidebar,
      child: Column(children: [
        ListenableBuilder(
          listenable: st,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(children: [
              Image.asset('assets/logo.png', width: 22, height: 22),
              const SizedBox(width: 8),
              Text('X Recover', style: xText(context, size: 14, weight: FontWeight.w700)),
              const Spacer(),
              if (st.devices.length > 1)
                SizedBox(
                  width: 150,
                  child: ComboBox<String>(
                    isExpanded: true,
                    value: st.selectedSerial,
                    items: [
                      for (final d in st.devices)
                        ComboBoxItem(value: d.serial, child: Text(d.model ?? d.serial, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: BackupJob.instance.isRunning ? null : (v) => v == null ? null : st.select(v),
                  ),
                ),
            ]),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: ListenableBuilder(
              listenable: Listenable.merge([st, model]),
              builder: (context, _) {
                final dev = st.selected;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (dev == null) const NoDeviceCard() else const DeviceCard(),
                  for (final g in const ['Cihaz', 'Yedekleme']) ...[
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 4),
                      child: Text(t(g), style: xText(context, size: 11, weight: FontWeight.w600, color: x.secondary)),
                    ),
                    for (final s in AppSection.values.where((s) => s.groupKey == g))
                      SidebarItem(section: s, selected: model.section == s, onTap: () => model.go(s)),
                  ],
                ]);
              },
            ),
          ),
        ),
        const MiniProgress(),
        const LanguagePicker(),
      ]),
    );
  }
}

class SidebarItem extends StatefulWidget {
  const SidebarItem({super.key, required this.section, required this.selected, required this.onTap});
  final AppSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<SidebarItem> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final accent = Theme.blue(context);
    final sel = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: sel ? accent : (hover ? x.hover : null),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(children: [
            SizedBox(width: 20, child: Icon(widget.section.icon, size: 15, color: sel ? Colors.white : accent)),
            const SizedBox(width: 10),
            Text(widget.section.title,
                style: xText(context,
                    size: 13,
                    weight: sel ? FontWeight.w600 : FontWeight.w400,
                    color: sel ? Colors.white : x.primary)),
          ]),
        ),
      ),
    );
  }
}

BoxDecoration _cardDeco(BuildContext context) {
  final x = XColors.of(context);
  return BoxDecoration(
    color: x.card,
    borderRadius: BorderRadius.circular(Theme.corner),
    border: Border.all(color: x.stroke),
  );
}

class NoDeviceCard extends StatelessWidget {
  const NoDeviceCard({super.key});

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      decoration: _cardDeco(context),
      child: Column(children: [
        const Opacity(opacity: 0.55, child: PhoneFrame(icon: FluentIcons.usb, width: 54)),
        const SizedBox(height: 10),
        Text(t('Android telefon bağlı değil'), style: xText(context, size: 14, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(t('USB kablosuyla bağlayın ve USB hata ayıklamasını açın.'),
            textAlign: TextAlign.center, style: xText(context, size: 11, color: x.secondary)),
      ]),
    );
  }
}

class DeviceCard extends StatefulWidget {
  const DeviceCard({super.key});

  @override
  State<DeviceCard> createState() => _DeviceCardState();
}

class _DeviceCardState extends State<DeviceCard> {
  bool details = false;
  final menu = FlyoutController();

  @override
  void dispose() {
    menu.dispose();
    super.dispose();
  }

  Future<void> _confirmPower(DeviceInfo info, {required bool shutdown}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => ContentDialog(
        title: Text(shutdown ? t('Telefon kapatılsın mı?') : t('Telefon yeniden başlatılsın mı?')),
        content: Text(shutdown
            ? t('{name} kapatılacak. Tekrar açmak için güç düğmesini kullanmanız gerekir.', {'name': info.displayName})
            : t('{name} yeniden başlatılacak. Açılınca otomatik olarak tekrar bağlanır.', {'name': info.displayName})),
        actions: [
          Button(child: Text(t('Vazgeç')), onPressed: () => Navigator.pop(context, false)),
          FilledButton(
              child: Text(shutdown ? t('Kapat') : t('Yeniden Başlat')), onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (ok != true) return;
    final serial = AppState.instance.selectedSerial!;
    shutdown ? await DeviceInfo.powerOff(serial) : await DeviceInfo.reboot(serial);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.instance;
    return ListenableBuilder(listenable: st, builder: (context, _) => _build(context));
  }

  Widget _build(BuildContext context) {
    final st = AppState.instance;
    final x = XColors.of(context);
    final dev = st.selected;
    if (dev == null) return const NoDeviceCard();
    final info = st.info;
    final ready = dev.state == DeviceState.device && info != null;
    final status = switch (dev.state) {
      DeviceState.unauthorized => t('İzin onayı bekleniyor'),
      DeviceState.offline => t('Bağlanıyor…'),
      DeviceState.noPermissions => t('USB izni yok'),
      DeviceState.device => info == null ? t('Bağlanıyor…') : '',
      DeviceState.unknown => t('Bağlantı hatası'),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(child: LivePhone()),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(ready ? info.displayName : (dev.model ?? 'Android'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: xText(context, size: 14, weight: FontWeight.w600)),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: ready ? Theme.green(context) : Theme.orange(context)),
                ),
              ]),
              Text(ready ? '${info.modelLine} · Android ${info.androidVersion}' : status,
                  maxLines: 2, style: xText(context, size: 12, color: x.secondary)),
            ]),
          ),
          if (ready)
            FlyoutTarget(
              controller: menu,
              child: XIconButton(
                icon: FluentIcons.more,
                plain: true,
                onPressed: () => menu.showFlyout(
                  builder: (context) => MenuFlyout(items: [
                    MenuFlyoutItem(text: Text(t('Bilgileri Yenile')), onPressed: st.refreshInfo),
                    const MenuFlyoutSeparator(),
                    MenuFlyoutItem(
                        text: Text(t('Yeniden Başlat…')),
                        onPressed: () => _confirmPower(info, shutdown: false)),
                    MenuFlyoutItem(text: Text(t('Kapat…')), onPressed: () => _confirmPower(info, shutdown: true)),
                  ]),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        if (dev.state == DeviceState.unauthorized)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(FluentIcons.lock, size: 14, color: Theme.orange(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(t('Telefonun kilidini açın ve “USB hata ayıklamasına izin ver”e dokunun.'),
                  style: xText(context, size: 12.5, color: Theme.orange(context))),
            ),
          ])
        else if (!ready)
          const Center(child: SizedBox(width: 16, height: 16, child: ProgressRing(strokeWidth: 2)))
        else
          ..._ready(context, info),
      ]),
    );
  }

  List<Widget> _ready(BuildContext context, DeviceInfo i) {
    final x = XColors.of(context);
    final level = i.batteryLevel ?? -1;
    return [
      Row(children: [
        Text(t('Depolama'), style: xText(context, size: 11, weight: FontWeight.w500)),
        const Spacer(),
        Text('${formatBytes(i.storageUsed)} / ${formatBytes(i.storageTotal)}',
            style: xText(context, size: 11, color: x.secondary)),
      ]),
      const SizedBox(height: 5),
      StorageBar(
          fraction: (i.storageTotal ?? 0) > 0 ? (i.storageUsed ?? 0) / i.storageTotal! : 0),
      const SizedBox(height: 12),
      Row(children: [
        StatPill(
          icon: BatteryGlyph(
              level: level < 0 ? 0 : level,
              charging: i.charging,
              color: level >= 0 && level < 20 ? Theme.red(context) : Theme.green(context)),
          title: level >= 0 ? fmtPercent(level) : '—',
          caption: i.charging ? t('Şarjda') : t('Pil'),
          tint: level >= 0 && level < 20 ? Theme.red(context) : Theme.green(context),
        ),
        const SizedBox(width: 8),
        StatPill(
          icon: const Icon(FluentIcons.heart_fill),
          title: i.healthText,
          caption: t('Pil sağlığı'),
          tint: i.healthGood ? Theme.pink(context) : Theme.orange(context),
        ),
        const SizedBox(width: 8),
        StatPill(
          icon: const Icon(FluentIcons.frigid),
          title: i.batteryTemp == null ? '—' : '${fmtDecimal(i.batteryTemp!, 1)}°',
          caption: t('Pil sıcaklığı'),
          tint: (i.batteryTemp ?? 0) >= 40 ? Theme.orange(context) : Theme.blue(context),
        ),
      ]),
      const SizedBox(height: 12),
      Disclosure(
        title: t('Cihaz ayrıntıları'),
        expanded: details,
        onChanged: (v) => setState(() => details = v),
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(children: [
            InfoRow(label: t('Seri No'), value: i.serial),
            InfoRow(label: t('Model kodu'), value: '${i.model} (${i.deviceCode})'),
            InfoRow(label: 'Android', value: '${i.androidVersion} (API ${i.sdk})'),
            if (i.securityPatch.isNotEmpty) InfoRow(label: t('Güvenlik yaması'), value: i.securityPatch),
            InfoRow(label: t('Yapı'), value: i.build),
            if (i.platform.isNotEmpty) InfoRow(label: t('İşlemci'), value: i.platform),
            if (i.ramTotal != null) InfoRow(label: t('Bellek'), value: formatBytes(i.ramTotal)),
            if (i.wifiIp.isNotEmpty) InfoRow(label: 'Wi-Fi IP', value: i.wifiIp),
          ]),
        ),
      ),
    ];
  }
}

class InfoRow extends StatefulWidget {
  const InfoRow({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  State<InfoRow> createState() => _InfoRowState();
}

class _InfoRowState extends State<InfoRow> {
  bool copied = false;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        SizedBox(width: 82, child: Text(widget.label, style: xText(context, size: 11, color: x.secondary))),
        Expanded(
          child: SelectableText(widget.value, maxLines: 1, style: xText(context, size: 11, mono: true)),
        ),
        Tooltip(
          message: t('Kopyala'),
          child: IconButton(
            icon: Icon(copied ? FluentIcons.check_mark : FluentIcons.copy, size: 11, color: Theme.blue(context)),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: widget.value));
              setState(() => copied = true);
              Timer(const Duration(milliseconds: 1200), () {
                if (mounted) setState(() => copied = false);
              });
            },
          ),
        ),
      ]),
    );
  }
}

/// The connected phone's live screen inside a drawn phone, with
/// screenshot / record / folder buttons underneath.
class LivePhone extends StatefulWidget {
  const LivePhone({super.key});

  @override
  State<LivePhone> createState() => _LivePhoneState();

  /// Moves the live screen into its own resizable window (Ctrl+Shift+L).
  static Future<void> popOut() async {
    final st = AppState.instance;
    final live = LiveScreen.instance;
    final serial = st.selectedSerial;
    final info = st.info;
    if (serial == null || info == null || live.detached || live.recording) return;
    live.detached = true;
    await live.stop();
    final ok = await WindowChannel.openLive(serial, info.displayName);
    if (!ok) {
      live.detached = false;
      await live.start(serial);
    }
  }
}

class _LivePhoneState extends State<LivePhone> {
  Timer? tick;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (LiveScreen.instance.recording && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = LiveScreen.instance;
    final st = AppState.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([live, st]),
      builder: (context, _) {
        const width = 150.0;
        final img = live.image;
        final c = live.client;
        var aspect = 2.05;
        if (img != null) {
          final pad = width * 0.045;
          aspect = ((width - 2 * pad) * img.height / img.width + 2 * pad) / width;
          aspect = aspect.clamp(1.6, 2.4);
        }
        final isLive = !live.detached && live.state == LiveState.running && img != null && c != null;
        final ready = st.connected && st.info != null;
        if (live.detached && ready) {
          return Column(children: [
            Stack(alignment: Alignment.center, children: [
              const PhoneFrame(width: width, icon: FluentIcons.open_in_new_window),
              Positioned(
                bottom: 40,
                child: Column(children: [
                  Text(t('Ayrı pencerede açık'),
                      style: xText(context, size: 11, weight: FontWeight.w600, color: Colors.white)),
                  const SizedBox(height: 8),
                  XButton(label: t('Panele Al'), small: true, onPressed: WindowChannel.closeLive),
                ]),
              ),
            ]),
          ]);
        }
        return Column(children: [
          Stack(alignment: Alignment.center, children: [
            PhoneFrame(
              width: width,
              aspect: aspect,
              icon: st.selected?.state == DeviceState.unauthorized ? FluentIcons.lock : FluentIcons.cell_phone,
              screen: isLive ? LiveSurface(client: c, image: img) : (ready ? const SizedBox() : null),
            ),
            if (!isLive && ready) _overlay(context, live),
            if (live.recording && live.recordingStarted != null)
              Positioned(
                bottom: 18,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Theme.red(context), borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(FluentIcons.record2, size: 10, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(_clock(DateTime.now().difference(live.recordingStarted!)),
                        style: xText(context, size: 11, weight: FontWeight.w600, color: Colors.white)),
                  ]),
                ),
              ),
          ]),
          if (isLive) ...[
            const SizedBox(height: 10),
            Row(mainAxisSize: MainAxisSize.min, children: [
              XIconButton(
                  icon: FluentIcons.camera,
                  small: true,
                  tooltip: t('Ekran görüntüsü (Ctrl+Shift+S)'),
                  onPressed: live.screenshot),
              const SizedBox(width: 8),
              XIconButton(
                icon: live.recording ? FluentIcons.stop_solid : FluentIcons.record2,
                small: true,
                color: Theme.red(context),
                tooltip: live.recording ? t('Kaydı durdur') : t('Ekranı kaydet (Ctrl+Shift+R)'),
                onPressed: live.savingRecording ? null : live.toggleRecording,
              ),
              const SizedBox(width: 8),
              XIconButton(
                  icon: FluentIcons.fabric_folder,
                  small: true,
                  tooltip: t('Kaydedilen görüntü ve videolar'),
                  onPressed: () => openFolder(LiveScreen.mediaFolder)),
              const SizedBox(width: 8),
              XIconButton(
                  icon: FluentIcons.open_in_new_window,
                  small: true,
                  tooltip: t('Ayrı pencerede aç (Ctrl+Shift+L)'),
                  onPressed: live.recording ? null : _popOut),
            ]),
          ],
        ]);
      },
    );
  }

  String _clock(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _popOut() => LivePhone.popOut();

  Widget _overlay(BuildContext context, LiveScreen live) {
    final st = AppState.instance;
    const white = Color(0xFFFFFFFF);
    final List<Widget> children;
    if (live.state == LiveState.error) {
      children = [
        const Icon(FluentIcons.warning, size: 20, color: white),
        const SizedBox(height: 6),
        Text(t('Ekran alınamadı'), style: xText(context, size: 11, weight: FontWeight.w600, color: white)),
        const SizedBox(height: 6),
        Tooltip(
          message: live.error ?? '',
          child: XButton(label: t('Tekrar Dene'), small: true, onPressed: () => live.start(st.selectedSerial!)),
        ),
      ];
    } else {
      children = [
        const SizedBox(width: 16, height: 16, child: ProgressRing(strokeWidth: 2, activeColor: white)),
        const SizedBox(height: 8),
        Text(t('Ekran bağlanıyor'), style: xText(context, size: 11, weight: FontWeight.w500, color: white)),
      ];
    }
    return SizedBox(width: 120, child: Column(mainAxisSize: MainAxisSize.min, children: children));
  }
}

/// Small progress card at the bottom of the sidebar while a backup runs.
class MiniProgress extends StatelessWidget {
  const MiniProgress({super.key});

  @override
  Widget build(BuildContext context) {
    final job = BackupJob.instance;
    return ListenableBuilder(
      listenable: job,
      builder: (context, _) {
        if (!job.isRunning) return const SizedBox.shrink();
        final x = XColors.of(context);
        return Padding(
          padding: const EdgeInsets.all(12),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => AppModel.instance.go(AppSection.backup),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: x.quaternary.withValues(alpha: x.quaternary.a * 1.2),
                    borderRadius: BorderRadius.circular(10)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Text(job.phase,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: xText(context, size: 11, weight: FontWeight.w600)),
                    ),
                    if (job.fraction != null)
                      Text(fmtPercent((job.fraction! * 100).floor()), style: xText(context, size: 11, color: x.secondary)),
                  ]),
                  const SizedBox(height: 6),
                  XProgress(value: job.fraction, height: 4),
                  if (job.speed > 0) ...[
                    const SizedBox(height: 6),
                    Text(t('{size}/sn', {'size': formatBytes(job.speed)}), style: xText(context, size: 10, color: x.secondary)),
                  ],
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Compact UI language selector at the bottom of the sidebar.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: x.separator))),
      child: Tooltip(
        message: 'Dil · Language · Ziman',
        child: Row(children: [
          Icon(FluentIcons.locale_language, size: 14, color: Theme.blue(context)),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Dil · Language · Ziman',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: xText(context, size: 11, color: x.secondary)),
          ),
          const SizedBox(width: 8),
          ComboBox<Lang>(
            value: L10n.instance.lang,
            items: [
              for (final l in Lang.values)
                ComboBoxItem(value: l, child: Text(l.label, style: xText(context, size: 12))),
            ],
            onChanged: (l) {
              if (l != null) L10n.instance.set(l);
            },
          ),
        ]),
      ),
    );
  }
}
