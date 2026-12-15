import 'dart:async';

import 'package:flutter/services.dart';
import 'package:fluent_ui/fluent_ui.dart';

import 'app_model.dart';
import 'app_state.dart';
import 'demo.dart';
import 'l10n.dart';
import 'services/live_screen.dart';
import 'services/window_channel.dart';
import 'ui/apps_page.dart';
import 'ui/backup_page.dart';
import 'ui/common.dart';
import 'ui/design.dart';
import 'ui/library_page.dart';
import 'ui/live_window.dart';
import 'ui/overview_page.dart';
import 'ui/restore_page.dart';
import 'ui/sidebar.dart';

const appName = 'X Recover Android';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  Demo.parse(args);
  await L10n.instance.init(override: Demo.lang);
  final st = AppState.instance;
  st.init().then((_) => AppModel.instance.init());
  st.addListener(_syncLive);
  WindowChannel.init();
  WindowChannel.onLiveClosed = _syncLive;
  runApp(const XRecoverApp());
}

/// Entry point of the detached live screen window (started by the runner).
@pragma('vm:entry-point')
Future<void> liveWindowMain(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await L10n.instance.init(override: args.length > 2 ? args[2] : null);
  runApp(LiveWindowApp(serial: args.isNotEmpty ? args[0] : '', title: args.length > 1 ? args[1] : ''));
}

/// Live screen follows the selected, ready device (like the Mac app).
void _syncLive() {
  final st = AppState.instance;
  if (Demo.enabled) return;
  final live = LiveScreen.instance;
  final want = st.connected && st.info != null ? st.selectedSerial : null;
  if (live.detached) {
    // The pop-out window owns the stream; close it if the phone went away.
    if (want == null) WindowChannel.closeLive();
    return;
  }
  if (want == null) {
    if (live.state != LiveState.idle) live.stop();
  } else if (live.serial != want || live.state == LiveState.idle) {
    live.start(want);
  }
}

class XRecoverApp extends StatelessWidget {
  const XRecoverApp({super.key});

  @override
  Widget build(BuildContext context) {
    FluentThemeData theme(Brightness b) => FluentThemeData(
          brightness: b,
          accentColor: AccentColor.swatch({
            'darkest': const Color(0xFF0050B8),
            'darker': const Color(0xFF005FD6),
            'dark': const Color(0xFF006CF0),
            'normal': b == Brightness.dark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF),
            'light': const Color(0xFF3D9BFF),
            'lighter': const Color(0xFF6DB3FF),
            'lightest': const Color(0xFF9DCBFF),
          }),
          fontFamily: 'Segoe UI Variable Text',
          scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xFF2B2B2B) : const Color(0xFFF5F5F7),
        );
    // Rebuild the whole tree (const widgets included) when the language changes.
    return ListenableBuilder(
      listenable: L10n.instance,
      builder: (context, _) => KeyedSubtree(key: ValueKey(L10n.instance.lang), child: _app(theme)),
    );
  }

  Widget _app(FluentThemeData Function(Brightness) theme) {
    return FluentApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      themeMode: switch (Demo.theme) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      },
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      locale: Locale(L10n.instance.lang.code),
      home: const RootView(),
    );
  }
}

class RootView extends StatefulWidget {
  const RootView({super.key});

  @override
  State<RootView> createState() => _RootViewState();
}

class _RootViewState extends State<RootView> {
  double sidebarWidth = 320;
  StreamSubscription<(String, String, bool)>? _notices;
  final _shotKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (Demo.enabled) {
      Demo.showPhone();
      Demo.capture(_shotKey);
    }
    _notices = LiveScreen.instance.notices.stream.listen(_showNotice);
  }

  @override
  void dispose() {
    _notices?.cancel();
    super.dispose();
  }

  void _showNotice((String, String, bool) n) {
    if (!mounted) return;
    displayInfoBar(context, alignment: Alignment.bottomRight, builder: (context, close) {
      return InfoBar(
        title: Text(n.$1),
        content: Text(n.$2, maxLines: 2, overflow: TextOverflow.ellipsis),
        severity: n.$3 ? InfoBarSeverity.success : InfoBarSeverity.error,
        action: n.$3
            ? Button(onPressed: () => openPath(LiveScreen.mediaFolder), child: Text(t('Klasörü aç')))
            : null,
        onClose: close,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final live = LiveScreen.instance;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true, shift: true): () {
          if (live.state == LiveState.running) live.screenshot();
        },
        const SingleActivator(LogicalKeyboardKey.keyR, control: true, shift: true): () {
          if (live.state == LiveState.running) live.toggleRecording();
        },
        const SingleActivator(LogicalKeyboardKey.keyL, control: true, shift: true): () {
          if (live.detached) {
            WindowChannel.closeLive();
          } else if (live.state == LiveState.running) {
            LivePhone.popOut();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: RepaintBoundary(
          key: _shotKey,
          child: Container(
          color: x.content,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: sidebarWidth, child: const Sidebar()),
            MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) =>
                    setState(() => sidebarWidth = (sidebarWidth + d.delta.dx).clamp(300.0, 380.0)),
                child: Container(
                  width: 5,
                  color: x.sidebar,
                  alignment: Alignment.centerRight,
                  child: Container(width: 1, color: x.separator),
                ),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: AppModel.instance,
                builder: (context, _) => switch (AppModel.instance.section) {
                  AppSection.overview => const OverviewPage(),
                  AppSection.apps => const AppsPage(),
                  AppSection.backup => const BackupPage(),
                  AppSection.library => const LibraryPage(),
                  AppSection.restore => const RestorePage(),
                },
              ),
            ),
          ]),
          ),
        ),
      ),
    );
  }
}
