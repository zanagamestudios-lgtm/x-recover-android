import 'dart:async';

import 'package:flutter/services.dart';
import 'package:fluent_ui/fluent_ui.dart';

import '../l10n.dart';
import '../services/live_screen.dart';
import '../services/scrcpy.dart';
import '../services/window_channel.dart';
import 'common.dart';
import 'design.dart';
import 'live_surface.dart';

/// App shown in the detached, resizable "Canlı Ekran" window. It runs in its
/// own engine and opens its own (higher resolution) scrcpy session.
class LiveWindowApp extends StatelessWidget {
  const LiveWindowApp({super.key, required this.serial, required this.title});
  final String serial;
  final String title;

  @override
  Widget build(BuildContext context) {
    FluentThemeData theme(Brightness b) => FluentThemeData(
          brightness: b,
          accentColor: Colors.blue,
          fontFamily: 'Segoe UI Variable Text',
        );
    return FluentApp(
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: LiveWindow(serial: serial, title: title),
    );
  }
}

class LiveWindow extends StatefulWidget {
  const LiveWindow({super.key, required this.serial, required this.title});
  final String serial;
  final String title;

  @override
  State<LiveWindow> createState() => _LiveWindowState();
}

const _topBarH = 44.0;
const _navBarH = 48.0;
const _pad = 6.0;

class _LiveWindowState extends State<LiveWindow> {
  final live = LiveScreen.instance;
  double? _sentAspect;
  bool pinned = false;
  Timer? tick;
  StreamSubscription<(String, String, bool)>? notices;

  @override
  void initState() {
    super.initState();
    live.maxSize = 1280;
    WindowChannel.setTitle(widget.title.isEmpty ? t('Canlı Ekran') : '${t('Canlı Ekran')} — ${widget.title}');
    live.start(widget.serial);
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (live.recording && mounted) setState(() {});
    });
    notices = live.notices.stream.listen((n) {
      if (!mounted) return;
      displayInfoBar(context, alignment: Alignment.bottomCenter, builder: (context, close) {
        return InfoBar(
          title: Text(n.$1),
          content: Text(n.$2, maxLines: 2, overflow: TextOverflow.ellipsis),
          severity: n.$3 ? InfoBarSeverity.success : InfoBarSeverity.error,
          onClose: close,
        );
      });
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    notices?.cancel();
    live.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true, shift: true): live.screenshot,
        const SingleActivator(LogicalKeyboardKey.keyR, control: true, shift: true): live.toggleRecording,
        const SingleActivator(LogicalKeyboardKey.keyL, control: true, shift: true): WindowChannel.closeSelf,
      },
      child: ListenableBuilder(
        listenable: live,
        builder: (context, _) {
          final c = live.client;
          final running = live.state == LiveState.running && c != null;
          final img = live.image;
          if (img != null) {
            final a = img.width / img.height;
            if (_sentAspect == null || (a - _sentAspect!).abs() > 0.01) {
              _sentAspect = a;
              WindowChannel.setAspect(a, _pad * 2, _topBarH + _navBarH + _pad * 2);
            }
          }
          return Container(
            color: x.content,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _topBar(context, running),
              Expanded(
                child: Container(
                  color: const Color(0xFF111111),
                  child: _screen(context),
                ),
              ),
              _navBar(context, running ? c : null),
            ]),
          );
        },
      ),
    );
  }

  Widget _topBar(BuildContext context, bool running) {
    final x = XColors.of(context);
    return Container(
      height: _topBarH,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: x.bar, border: Border(bottom: BorderSide(color: x.separator))),
      child: Row(children: [
        Image.asset('assets/logo.png', width: 18, height: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(widget.title,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: xText(context, size: 13, weight: FontWeight.w600)),
        ),
        if (live.recording && live.recordingStarted != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Theme.red(context), borderRadius: BorderRadius.circular(20)),
            child: Text(_clock(DateTime.now().difference(live.recordingStarted!)),
                style: xText(context, size: 11, weight: FontWeight.w600, color: Colors.white)),
          ),
          const SizedBox(width: 8),
        ],
        XIconButton(
            icon: FluentIcons.camera,
            small: true,
            tooltip: t('Ekran görüntüsü (Ctrl+Shift+S)'),
            onPressed: running ? live.screenshot : null),
        const SizedBox(width: 6),
        XIconButton(
          icon: live.recording ? FluentIcons.stop_solid : FluentIcons.record2,
          small: true,
          color: Theme.red(context),
          tooltip: live.recording ? t('Kaydı durdur') : t('Ekranı kaydet (Ctrl+Shift+R)'),
          onPressed: running && !live.savingRecording ? live.toggleRecording : null,
        ),
        const SizedBox(width: 6),
        XIconButton(
            icon: FluentIcons.fabric_folder,
            small: true,
            tooltip: t('Kaydedilen görüntü ve videolar'),
            onPressed: () => openFolder(LiveScreen.mediaFolder)),
        const SizedBox(width: 6),
        XIconButton(
          icon: pinned ? FluentIcons.pinned_solid : FluentIcons.pinned,
          small: true,
          color: pinned ? Theme.blue(context) : null,
          tooltip: pinned ? t('Üstte tutmayı kapat') : t('Her zaman üstte'),
          onPressed: () {
            setState(() => pinned = !pinned);
            WindowChannel.setTopmost(pinned);
          },
        ),
        const SizedBox(width: 6),
        XIconButton(
          icon: FluentIcons.dock_left,
          small: true,
          tooltip: t('Panele geri al (Ctrl+Shift+L)'),
          onPressed: WindowChannel.closeSelf,
        ),
      ]),
    );
  }

  Widget _screen(BuildContext context) {
    const white = Color(0xFFFFFFFF);
    final img = live.image;
    final c = live.client;
    if (live.state == LiveState.running && img != null && c != null) {
      return Padding(padding: const EdgeInsets.all(_pad), child: LiveSurface(client: c, image: img));
    }
    if (live.state == LiveState.error) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(FluentIcons.warning, size: 28, color: white),
          const SizedBox(height: 8),
          Text(t('Ekran alınamadı'), style: xText(context, size: 14, weight: FontWeight.w600, color: white)),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(live.error ?? '',
                textAlign: TextAlign.center, style: xText(context, size: 11, color: const Color(0xAAFFFFFF))),
          ),
          const SizedBox(height: 10),
          XButton(label: t('Tekrar Dene'), onPressed: () => live.start(widget.serial)),
        ]),
      );
    }
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(width: 22, height: 22, child: ProgressRing(strokeWidth: 2.5, activeColor: white)),
        const SizedBox(height: 10),
        Text(t('Ekran bağlanıyor'), style: xText(context, size: 12, color: white)),
      ]),
    );
  }

  Widget _navBar(BuildContext context, ScrcpyClient? c) {
    final x = XColors.of(context);
    Widget b(IconData icon, String tip, VoidCallback f) =>
        XIconButton(icon: icon, tooltip: tip, plain: true, onPressed: c == null ? null : f);
    return Container(
      height: _navBarH,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: x.bar, border: Border(top: BorderSide(color: x.separator))),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        b(FluentIcons.volume1, t('Sesi kıs'), () => c!.pressKey(AKey.volumeDown)),
        b(FluentIcons.volume3, t('Sesi aç'), () => c!.pressKey(AKey.volumeUp)),
        b(FluentIcons.back, t('Geri (sağ tık, Esc)'), () => c!.pressKey(AKey.back)),
        b(FluentIcons.circle_ring, t('Ana ekran (orta tık)'), () => c!.pressKey(AKey.home)),
        b(FluentIcons.stack, t('Son uygulamalar'), () => c!.pressKey(AKey.appSwitch)),
        b(FluentIcons.ringer, t('Bildirimler'), () => c!.expandNotifications()),
        b(FluentIcons.rotate, t('Ekranı döndür'), () => c!.rotate()),
        b(FluentIcons.power_button, t('Güç'), () => c!.pressKey(AKey.power)),
      ]),
    );
  }

  String _clock(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
