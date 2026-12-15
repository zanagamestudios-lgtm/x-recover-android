import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../services/layout.dart';
import '../services/app_backup.dart';
import '../services/fs_utils.dart';
import 'common.dart';
import 'design.dart';

enum _Sort { size, name }

/// Cache so switching pages does not reload the list.
class _AppsCache {
  static String? serial;
  static List<AppInfo>? apps;
  static bool system = false;
}

class AppsPage extends StatefulWidget {
  const AppsPage({super.key});

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  final st = AppState.instance;
  bool loading = false;
  String? error;
  String query = '';
  _Sort sort = _Sort.size;
  final selected = <String>{};
  bool running = false;
  bool cancelled = false;
  Process? current;
  int done = 0, total = 0, failed = 0;

  List<AppInfo>? get apps => _AppsCache.serial == st.selectedSerial ? _AppsCache.apps : null;

  Future<void> _load({bool force = false}) async {
    final serial = st.selectedSerial;
    if (serial == null || loading) return;
    if (!force && apps != null) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final list = await AppService(serial).list(includeSystem: _AppsCache.system);
      _AppsCache.serial = serial;
      _AppsCache.apps = list;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _backup() async {
    final root = st.deviceRoot;
    final list = apps?.where((a) => selected.contains(a.package)).toList() ?? [];
    if (root == null || list.isEmpty) return;
    final svc = AppService(st.selectedSerial!);
    setState(() {
      running = true;
      cancelled = false;
      done = failed = 0;
      total = list.length;
    });
    for (final a in list) {
      if (cancelled) break;
      bool ok;
      try {
        ok = await svc.backup(a, root, onProcess: (pr) => current = pr);
      } catch (_) {
        ok = false;
      }
      if (!mounted) return;
      setState(() => ok ? done++ : failed++);
    }
    current = null;
    if (mounted) setState(() => running = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final ready = st.connected && st.info != null;
        if (ready && apps == null && !loading && error == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _load());
        }
        final list = apps ?? [];
        final totalSize = list.fold<int>(0, (s, a) => s + (a.totalSize ?? 0));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          XHeader(
            title: t('Uygulamalar'),
            subtitle: list.isEmpty
                ? t('Telefondaki uygulamalar')
                : t('{n} uygulama · toplam {size}', {'n': list.length, 'size': formatBytes(totalSize)}),
            trailing: [
              Text(t('Sırala'), style: xText(context, size: 12)),
              Segmented<_Sort>(
                values: const [_Sort.size, _Sort.name],
                labels: [t('Boyut'), t('Ad')],
                value: sort,
                onChanged: (v) => setState(() => sort = v),
              ),
              SearchField(onChanged: (v) => setState(() => query = v)),
              XIconButton(
                icon: FluentIcons.refresh,
                tooltip: t('Yenile'),
                onPressed: ready && !loading ? () => _load(force: true) : null,
              ),
            ],
          ),
          Expanded(child: _body(context, ready)),
        ]);
      },
    );
  }

  Widget _body(BuildContext context, bool ready) {
    final x = XColors.of(context);
    if (!ready) {
      return EmptyState(
          icon: FluentIcons.grid_view_medium,
          title: t('Telefon bağlı değil'),
          text: t('Uygulama listesi için Android telefonu bağlayın.'));
    }
    if (loading && apps == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ProgressRing(),
          const SizedBox(height: 10),
          Text(t('Uygulamalar okunuyor…'), style: xText(context, color: x.secondary)),
        ]),
      );
    }
    if (error != null) {
      return EmptyState(icon: FluentIcons.warning, title: t('Liste alınamadı'), text: error!);
    }
    final all = apps ?? [];
    final q = query.toLowerCase();
    final filtered = all
        .where((a) => q.isEmpty || a.package.toLowerCase().contains(q) || appLabel(a.package).toLowerCase().contains(q))
        .toList();
    if (sort == _Sort.name) {
      filtered.sort((a, b) => appLabel(a.package).toLowerCase().compareTo(appLabel(b.package).toLowerCase()));
    }
    final maxSize = all.fold<int>(1, (m, a) => (a.totalSize ?? 0) > m ? a.totalSize! : m);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _actionBar(context, filtered),
      Expanded(
        child: ListView.builder(
          itemCount: filtered.length,
          itemBuilder: (context, i) => _row(context, filtered[i], i, maxSize),
        ),
      ),
    ]);
  }

  Widget _actionBar(BuildContext context, List<AppInfo> visible) {
    final x = XColors.of(context);
    final allSel = visible.isNotEmpty && visible.every((a) => selected.contains(a.package));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: x.separator))),
      child: Row(children: [
        Checkbox(
          checked: allSel,
          onChanged: running
              ? null
              : (v) => setState(() {
                    if (v == true) {
                      selected.addAll(visible.map((a) => a.package));
                    } else {
                      selected.removeAll(visible.map((a) => a.package));
                    }
                  }),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            running
                ? t('APK yedekleniyor: {done} / {total}', {'done': done + failed, 'total': total}) +
                    (failed > 0 ? t(' · {n} hata', {'n': failed}) : '')
                : (total > 0
                    ? t('{n} APK yedeklendi', {'n': done}) +
                        (failed > 0 ? t(' · {n} hata', {'n': failed}) : '') +
                        t(' · {n} seçili', {'n': selected.length})
                    : (selected.isEmpty
                        ? t('APK yedeği için uygulama seçin')
                        : t('{n} uygulama seçili', {'n': selected.length}))),
            style: xText(context, size: 12, color: x.secondary),
          ),
        ),
        Text(t('Sistem uygulamaları'), style: xText(context, size: 12)),
        const SizedBox(width: 6),
        ToggleSwitch(
          checked: _AppsCache.system,
          onChanged: running || loading
              ? null
              : (v) {
                  setState(() => _AppsCache.system = v);
                  _load(force: true);
                },
        ),
        const SizedBox(width: 14),
        if (total > 0 && !running && st.deviceRoot != null) ...[
          XIconButton(
              icon: FluentIcons.folder_open,
              tooltip: t('APK klasörünü aç'),
              onPressed: () => openFolder(Layout.read(st.deviceRoot!).appsDir(st.deviceRoot!))),
          const SizedBox(width: 8),
        ],
        if (running)
          XButton(
              label: t('Durdur'),
              destructive: true,
              onPressed: () {
                cancelled = true;
                current?.kill();
              })
        else
          XButton(
            label: selected.isEmpty ? t('APK Yedekle') : t('{n} APK Yedekle', {'n': selected.length}),
            icon: FluentIcons.download,
            prominent: true,
            onPressed: selected.isEmpty || st.deviceRoot == null ? null : _backup,
          ),
      ]),
    );
  }

  Widget _row(BuildContext context, AppInfo a, int i, int maxSize) {
    final x = XColors.of(context);
    final sel = selected.contains(a.package);
    final name = appLabel(a.package);
    final hue = (a.package.hashCode % 360).abs().toDouble();
    return GestureDetector(
      onTap: running ? null : () => setState(() => sel ? selected.remove(a.package) : selected.add(a.package)),
      child: Container(
        color: sel
            ? Theme.blue(context).withValues(alpha: 0.14)
            : (i.isOdd ? x.quaternary.withValues(alpha: x.quaternary.a * 0.5) : null),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(children: [
          Checkbox(
            checked: sel,
            onChanged: running ? null : (v) => setState(() => v == true ? selected.add(a.package) : selected.remove(a.package)),
          ),
          const SizedBox(width: 12),
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              gradient: LinearGradient(
                colors: [
                  HSLColor.fromAHSL(1, hue, 0.65, 0.58).toColor(),
                  HSLColor.fromAHSL(1, (hue + 30) % 360, 0.65, 0.45).toColor(),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                style: xText(context, size: 18, weight: FontWeight.w700, color: Colors.white)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(name, overflow: TextOverflow.ellipsis, style: xText(context, size: 13.5, weight: FontWeight.w500))),
                if (a.system) ...[const SizedBox(width: 6), Tag(t('Sistem'), tint: Theme.gray(context))],
              ]),
              Text('${a.package}${a.versionCode != null ? ' · ${a.versionCode}' : ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: xText(context, size: 11, color: x.secondary)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(formatBytes(a.totalSize), style: xText(context, size: 13, weight: FontWeight.w500)),
            const SizedBox(height: 4),
            SizedBox(
              width: 120,
              child: Container(
                height: 4,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(color: x.quaternary, borderRadius: BorderRadius.circular(4)),
                child: FractionallySizedBox(
                  widthFactor: ((a.totalSize ?? 0) / maxSize).clamp(0.0, 1.0),
                  child: Container(
                      decoration: BoxDecoration(color: Theme.blue(context), borderRadius: BorderRadius.circular(4))),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(t('Uygulama {app} · Veri {data}', {'app': formatBytes(a.appSize), 'data': formatBytes(a.dataSize)}),
                style: xText(context, size: 10, color: x.tertiary)),
          ]),
        ]),
      ),
    );
  }
}

/// Readable name guess from a package id (com.whatsapp → WhatsApp).
String appLabel(String pkg) {
  // Generic (non-brand) names are Turkish keys and go through t().
  const generic = {'Haritalar', 'Google Foto'};
  const known = {
    'com.whatsapp': 'WhatsApp',
    'com.whatsapp.w4b': 'WhatsApp Business',
    'com.instagram.android': 'Instagram',
    'com.facebook.katana': 'Facebook',
    'com.facebook.orca': 'Messenger',
    'org.telegram.messenger': 'Telegram',
    'com.google.android.youtube': 'YouTube',
    'com.zhiliaoapp.musically': 'TikTok',
    'com.ss.android.ugc.trill': 'TikTok',
    'com.twitter.android': 'X',
    'com.spotify.music': 'Spotify',
    'com.snapchat.android': 'Snapchat',
    'com.netflix.mediaclient': 'Netflix',
    'com.google.android.apps.maps': 'Haritalar', // t('Haritalar')
    'com.google.android.gm': 'Gmail',
    'com.android.chrome': 'Chrome',
    'com.google.android.apps.photos': 'Google Foto', // t('Google Foto')
    'com.openai.chatgpt': 'ChatGPT',
    'com.microsoft.teams': 'Teams',
    'us.zoom.videomeetings': 'Zoom',
    'com.trendyol.android': 'Trendyol',
    'com.getir': 'Getir',
  };
  final k = known[pkg];
  if (k != null) return generic.contains(k) ? t(k) : k;
  final parts = pkg.split('.');
  const genericParts = {'android', 'app', 'mobile', 'client', 'com', 'org', 'net', 'apps', 'free', 'pro', 'tr', 'gm'};
  final name = parts.reversed.firstWhere((s) => !genericParts.contains(s), orElse: () => parts.last);
  return name.isEmpty ? pkg : name[0].toUpperCase() + name.substring(1);
}
