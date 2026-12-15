import '../l10n.dart';
import 'adb.dart';

class DeviceInfo {
  DeviceInfo({
    required this.serial,
    required this.manufacturer,
    required this.model,
    required this.marketName,
    required this.androidVersion,
    required this.sdk,
    required this.batteryLevel,
    required this.charging,
    required this.batteryHealth,
    required this.batteryTemp,
    required this.storageTotal,
    required this.storageFree,
    required this.ramTotal,
    required this.ramFree,
    required this.deviceCode,
    required this.build,
    required this.securityPatch,
    required this.platform,
    required this.wifiIp,
  });

  final String serial;
  final String manufacturer;
  final String model;
  final String? marketName;
  final String androidVersion;
  final int sdk;
  final int? batteryLevel;
  final bool charging;
  final int? batteryHealth; // BatteryManager.BATTERY_HEALTH_*
  final double? batteryTemp; // °C
  final int? storageTotal; // bytes
  final int? storageFree; // bytes
  final int? ramTotal; // bytes
  final int? ramFree; // bytes
  final String deviceCode;
  final String build;
  final String securityPatch;
  final String platform;
  final String wifiIp;

  String get displayName {
    if (marketName != null && marketName!.isNotEmpty) return marketName!;
    final m = _cap(manufacturer);
    if (model.toLowerCase().startsWith(manufacturer.toLowerCase())) return model;
    return '$m $model'.trim();
  }

  /// "Samsung SM-S911B" style model line.
  String get modelLine {
    final m = _cap(manufacturer);
    if (model.toLowerCase().startsWith(manufacturer.toLowerCase())) return model;
    return '$m $model'.trim();
  }

  int? get storageUsed =>
      storageTotal != null && storageFree != null ? storageTotal! - storageFree! : null;

  String get healthText => switch (batteryHealth) {
        2 => t('İyi'),
        3 => t('Aşırı ısınma'),
        4 => t('Bozuk'),
        5 => t('Aşırı voltaj'),
        6 => t('Arıza'),
        7 => t('Soğuk'),
        _ => '—',
      };

  bool get healthGood => batteryHealth == null || batteryHealth == 2;

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static Future<DeviceInfo> load(String serial) async {
    final adb = Adb.instance;
    final out = await adb.shell(
        serial,
        'getprop; echo __BATTERY__; dumpsys battery; echo __DF__; df -k /data; '
        'echo __MEM__; head -3 /proc/meminfo; echo __IP__; ip -f inet addr show wlan0 2>/dev/null');
    final sections = out.split(RegExp(r'^__(BATTERY|DF|MEM|IP)__$', multiLine: true));
    String sec(int i) => i < sections.length ? sections[i] : '';

    final props = <String, String>{};
    final propRe = RegExp(r'^\[([^\]]+)\]: \[(.*)\]$');
    for (final line in sec(0).split('\n')) {
      final m = propRe.firstMatch(line.trim());
      if (m != null) props[m.group(1)!] = m.group(2)!;
    }

    int? level;
    int? health;
    double? temp;
    var charging = false;
    for (final line in sec(1).split('\n')) {
      final t = line.trim();
      int? val(String key) =>
          t.startsWith('$key:') ? int.tryParse(t.substring(key.length + 1).trim()) : null;
      level = val('level') ?? level;
      health = val('health') ?? health;
      final tv = val('temperature');
      if (tv != null) temp = tv / 10;
      final s = val('status');
      if (s != null) charging = s == 2 || s == 5;
    }

    int? total;
    int? free;
    for (final line in sec(2).trim().split('\n').skip(1)) {
      final cols = line.trim().split(RegExp(r'\s+'));
      if (cols.length >= 4) {
        final t = int.tryParse(cols[1]);
        final a = int.tryParse(cols[3]);
        if (t != null && a != null) {
          total = t * 1024;
          free = a * 1024;
          break;
        }
      }
    }

    int? memTotal;
    int? memAvail;
    for (final line in sec(3).split('\n')) {
      final m = RegExp(r'^(\w+):\s+(\d+)').firstMatch(line.trim());
      if (m == null) continue;
      final kb = int.parse(m.group(2)!) * 1024;
      if (m.group(1) == 'MemTotal') memTotal = kb;
      if (m.group(1) == 'MemAvailable') memAvail = kb;
    }

    final ip = RegExp(r'inet (\d+\.\d+\.\d+\.\d+)').firstMatch(sec(4))?.group(1) ?? '';

    String? market;
    for (final k in const [
      'ro.product.marketname',
      'ro.product.vendor.marketname',
      'ro.product.odm.marketname',
      'ro.vendor.oplus.market.name',
      'ro.oppo.market.name',
      'ro.config.marketing_name',
      'ro.product.model.display',
    ]) {
      final v = props[k];
      if (v != null && v.trim().isNotEmpty) {
        market = v.trim();
        break;
      }
    }

    String prop(String k) => props[k]?.trim() ?? '';
    final soc = [prop('ro.soc.manufacturer'), prop('ro.soc.model')].where((s) => s.isNotEmpty).join(' ');

    return DeviceInfo(
      serial: prop('ro.serialno').isNotEmpty ? prop('ro.serialno') : serial,
      manufacturer: prop('ro.product.manufacturer'),
      model: props['ro.product.model'] ?? serial,
      marketName: market,
      androidVersion: props['ro.build.version.release'] ?? '?',
      sdk: int.tryParse(prop('ro.build.version.sdk')) ?? 0,
      batteryLevel: level,
      charging: charging,
      batteryHealth: health,
      batteryTemp: temp,
      storageTotal: total,
      storageFree: free,
      ramTotal: memTotal,
      ramFree: memAvail,
      deviceCode: prop('ro.product.device'),
      build: prop('ro.build.display.id'),
      securityPatch: prop('ro.build.version.security_patch'),
      platform: soc.isNotEmpty ? soc : prop('ro.board.platform'),
      wifiIp: ip,
    );
  }

  static Future<void> reboot(String serial) => Adb.instance.run(['reboot'], serial: serial);
  static Future<void> powerOff(String serial) =>
      Adb.instance.run(['shell', 'reboot -p'], serial: serial);
}
