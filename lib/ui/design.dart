import 'package:fluent_ui/fluent_ui.dart';

import '../l10n.dart';

/// Visual language ported from the Mac "X Recover" app (DesignSystem.swift).
abstract final class Theme {
  static const corner = 14.0;
  static const pagePadding = 28.0;
  static const maxContent = 1040.0;
  static const brandA = Color(0xFF0D6BFA);
  static const brandB = Color(0xFF33C7E0);
  static const brand = LinearGradient(
      colors: [brandA, brandB], begin: Alignment.topLeft, end: Alignment.bottomRight);

  // System tints (macOS dark/light).
  static Color blue(BuildContext c) => _d(c) ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
  static Color green(BuildContext c) => _d(c) ? const Color(0xFF30D158) : const Color(0xFF28CD41);
  static Color orange(BuildContext c) => _d(c) ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
  static Color red(BuildContext c) => _d(c) ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
  static Color pink(BuildContext c) => _d(c) ? const Color(0xFFFF375F) : const Color(0xFFFF2D55);
  static Color indigo(BuildContext c) => _d(c) ? const Color(0xFF5E5CE6) : const Color(0xFF5856D6);
  static Color yellow(BuildContext c) => _d(c) ? const Color(0xFFFFD60A) : const Color(0xFFFFCC00);
  static Color teal(BuildContext c) => _d(c) ? const Color(0xFF40C8E0) : const Color(0xFF30B0C7);
  static Color gray(BuildContext c) => const Color(0xFF8E8E93);

  static bool _d(BuildContext c) => FluentTheme.of(c).brightness == Brightness.dark;
}

/// Surface colors (sidebar, content, cards, separators, text).
class XColors {
  const XColors._(this.dark);
  final bool dark;

  static XColors of(BuildContext c) =>
      XColors._(FluentTheme.of(c).brightness == Brightness.dark);

  Color get sidebar => dark ? const Color(0xFF2A2A2C) : const Color(0xFFE8E8EA);
  Color get content => dark ? const Color(0xFF2B2B2B) : const Color(0xFFF5F5F7);
  Color get bar => dark ? const Color(0xFF262626) : const Color(0xFFEDEDEF);
  Color get card => dark ? const Color(0xFF323234) : const Color(0xFFFFFFFF);
  Color get stroke => dark ? const Color(0x24FFFFFF) : const Color(0x1A000000);
  Color get separator => dark ? const Color(0x33000000) : const Color(0x1F000000);
  Color get quaternary => dark ? const Color(0x1AFFFFFF) : const Color(0x0F000000);
  Color get hover => dark ? const Color(0x14FFFFFF) : const Color(0x0D000000);
  Color get primary => dark ? const Color(0xFFF2F2F2) : const Color(0xFF1D1D1F);
  Color get secondary => dark ? const Color(0x99EBEBF5) : const Color(0x993C3C43);
  Color get tertiary => dark ? const Color(0x4DEBEBF5) : const Color(0x4D3C3C43);
}

TextStyle xText(BuildContext c,
    {double size = 13, FontWeight weight = FontWeight.w400, Color? color, bool mono = false}) {
  return TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color ?? XColors.of(c).primary,
    fontFamily: mono ? 'Cascadia Mono' : null,
    fontFamilyFallback: mono ? const ['Consolas', 'Courier New'] : null,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Title 22 bold + secondary subtitle, actions on the right, bar background.
class XHeader extends StatelessWidget {
  const XHeader({super.key, required this.title, this.subtitle = '', this.trailing = const [], this.onBack});
  final String title;
  final String subtitle;
  final List<Widget> trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Theme.pagePadding, vertical: 16),
      decoration: BoxDecoration(
        color: x.bar,
        border: Border(bottom: BorderSide(color: x.separator)),
      ),
      child: Row(children: [
        if (onBack != null) ...[
          XIconButton(icon: FluentIcons.chevron_left, tooltip: t('Geri'), onPressed: onBack, plain: true),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: xText(context, size: 22, weight: FontWeight.w700)),
            if (subtitle.isNotEmpty)
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: xText(context, size: 12.5, color: x.secondary)),
          ]),
        ),
        for (var i = 0; i < trailing.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          trailing[i],
        ],
      ]),
    );
  }
}

/// Scrollable page body: max width 1040, padding 28, spacing 20.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Theme.pagePadding),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Theme.maxContent),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 20),
              children[i],
            ],
          ]),
        ),
      ),
    );
  }
}

/// `.card()` from the Mac app: padding 18, radius 16, secondary background, hairline.
class XCard extends StatelessWidget {
  const XCard({super.key, required this.child, this.tint, this.padding = 18, this.radius = 16});
  final Widget child;
  final Color? tint;
  final double padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: x.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: tint?.withValues(alpha: 0.5) ?? x.stroke),
      ),
      child: child,
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.tint});
  final String text;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final t = tint ?? Theme.blue(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: t.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: xText(context, size: 10.5, weight: FontWeight.w600, color: t)),
    );
  }
}

/// Rounded icon tile with a gradient of [tint] (ActionCard / CategoryTile).
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.tint, this.size = 40, this.radius = 10, this.iconSize});
  final IconData icon;
  final Color tint;
  final double size;
  final double radius;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(tint);
    final top = hsl.withLightness((hsl.lightness + 0.08).clamp(0, 1)).toColor();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(colors: [top, tint], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      child: Icon(icon, size: iconSize ?? size * 0.48, color: Colors.white),
    );
  }
}

/// macOS-like push button: bordered (default), prominent (accent) or link.
class XButton extends StatefulWidget {
  const XButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.prominent = false,
    this.link = false,
    this.large = false,
    this.small = false,
    this.destructive = false,
    this.iconColor,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool prominent;
  final bool link;
  final bool large;
  final bool small;
  final bool destructive;
  final Color? iconColor;

  @override
  State<XButton> createState() => _XButtonState();
}

class _XButtonState extends State<XButton> {
  bool hover = false;
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final enabled = widget.onPressed != null;
    final accent = Theme.blue(context);
    Color fg;
    Color bg;
    if (widget.link) {
      fg = accent;
      bg = const Color(0x00000000);
    } else if (widget.prominent) {
      fg = Colors.white;
      bg = accent;
    } else {
      fg = widget.destructive ? Theme.red(context) : x.primary;
      bg = x.dark ? const Color(0x24FFFFFF) : const Color(0xFFFFFFFF);
    }
    if (enabled && !widget.link) {
      if (down) {
        bg = Color.alphaBlend(const Color(0x22000000), bg);
      } else if (hover) {
        bg = Color.alphaBlend(x.dark ? const Color(0x14FFFFFF) : const Color(0x0A000000), bg);
      }
    }
    final vPad = widget.large ? 7.0 : (widget.small ? 3.0 : 4.5);
    final hPad = widget.large ? 16.0 : (widget.small ? 8.0 : 11.0);
    final fs = widget.large ? 13.5 : (widget.small ? 11.5 : 12.5);
    Widget content = Row(mainAxisSize: MainAxisSize.min, children: [
      if (widget.icon != null) ...[
        Icon(widget.icon, size: fs + 1, color: widget.iconColor ?? fg),
        if (widget.label.isNotEmpty) const SizedBox(width: 6),
      ],
      if (widget.label.isNotEmpty)
        Text(widget.label,
            style: xText(context,
                size: fs,
                weight: widget.prominent || widget.large ? FontWeight.w600 : FontWeight.w500,
                color: fg)),
    ]);
    if (widget.link) {
      content = DefaultTextStyle.merge(
          style: TextStyle(decoration: hover ? TextDecoration.underline : null), child: content);
    }
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => hover = true),
        onExit: (_) => setState(() => hover = down = false),
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => down = true) : null,
          onTapCancel: () => setState(() => down = false),
          onTapUp: enabled ? (_) => setState(() => down = false) : null,
          onTap: widget.onPressed,
          child: Container(
            padding: widget.link ? EdgeInsets.zero : EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
            decoration: widget.link
                ? null
                : BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(widget.large ? 8 : 6),
                    border: widget.prominent ? null : Border.all(color: x.stroke),
                    boxShadow: widget.prominent || x.dark
                        ? null
                        : const [BoxShadow(color: Color(0x14000000), blurRadius: 1, offset: Offset(0, 0.5))],
                  ),
            child: content,
          ),
        ),
      ),
    );
  }
}

class XIconButton extends StatelessWidget {
  const XIconButton({super.key, required this.icon, this.tooltip, this.onPressed, this.color, this.plain = false, this.small = false});
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final bool plain;
  final bool small;

  @override
  Widget build(BuildContext context) {
    Widget b;
    if (plain) {
      b = IconButton(
        icon: Icon(icon, size: small ? 13 : 16, color: color ?? XColors.of(context).secondary),
        onPressed: onPressed,
      );
    } else {
      b = _IconBordered(icon: icon, onPressed: onPressed, color: color, small: small);
    }
    return tooltip == null ? b : Tooltip(message: tooltip!, child: b);
  }
}

class _IconBordered extends StatelessWidget {
  const _IconBordered({required this.icon, this.onPressed, this.color, this.small = false});
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return XButton(label: '', icon: icon, onPressed: onPressed, small: small, iconColor: color);
  }
}

/// Capsule progress bar (storage) with the brand gradient.
class StorageBar extends StatelessWidget {
  const StorageBar({super.key, required this.fraction, this.height = 7});
  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    final f = fraction.clamp(0.0, 1.0);
    return LayoutBuilder(builder: (context, c) {
      return Container(
        height: height,
        decoration: BoxDecoration(color: x.quaternary, borderRadius: BorderRadius.circular(height)),
        alignment: Alignment.centerLeft,
        child: Container(
          width: (c.maxWidth * f).clamp(height - 1, c.maxWidth),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height),
            gradient: f > 0.9
                ? LinearGradient(colors: [Theme.red(context), Theme.red(context).withValues(alpha: 0.8)])
                : Theme.brand,
          ),
        ),
      );
    });
  }
}

/// Linear determinate/indeterminate progress (accent).
class XProgress extends StatelessWidget {
  const XProgress({super.key, this.value, this.height = 6});
  final double? value;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (value == null) return const ProgressBar();
    final x = XColors.of(context);
    return LayoutBuilder(builder: (context, c) {
      return Container(
        height: height,
        decoration: BoxDecoration(color: x.quaternary, borderRadius: BorderRadius.circular(height)),
        alignment: Alignment.centerLeft,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: c.maxWidth * value!.clamp(0.0, 1.0),
          decoration: BoxDecoration(color: Theme.blue(context), borderRadius: BorderRadius.circular(height)),
        ),
      );
    });
  }
}

/// Little stat box in the device card.
class StatPill extends StatelessWidget {
  const StatPill({super.key, required this.icon, required this.title, required this.caption, required this.tint});
  final Widget icon;
  final String title;
  final String caption;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: x.quaternary.withValues(alpha: x.quaternary.a * 0.9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(children: [
          IconTheme.merge(data: IconThemeData(color: tint, size: 13), child: icon),
          const SizedBox(height: 3),
          Text(title, style: xText(context, size: 13, weight: FontWeight.w600)),
          Text(caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: xText(context, size: 9.5, color: x.secondary)),
        ]),
      ),
    );
  }
}

/// Ring gauge (Overview hero).
class RingGauge extends StatelessWidget {
  const RingGauge({super.key, required this.title, required this.value, required this.caption, required this.tint, this.center});
  final String title;
  final double value;
  final String caption;
  final Color tint;
  final String? center;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: x.quaternary.withValues(alpha: x.quaternary.a * 0.8), borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 44,
          height: 44,
          child: CustomPaint(
            painter: _RingPainter(value.clamp(0, 1), tint, x.quaternary),
            child: Center(
              child: Text(center ?? '${(value * 100).round()}',
                  style: xText(context, size: 11, weight: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: xText(context, size: 13, weight: FontWeight.w500)),
          Text(caption, style: xText(context, size: 11, color: x.secondary)),
        ]),
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.tint, this.track);
  final double value;
  final Color tint;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(3);
    canvas.drawArc(r, 0, 6.2832, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = track);
    canvas.drawArc(r, -1.5708, 6.2832 * value, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..color = tint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.tint != tint;
}

/// Metric box in the progress panel.
class Metric extends StatelessWidget {
  const Metric({super.key, required this.title, required this.value});
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: x.quaternary.withValues(alpha: x.quaternary.a * 0.8), borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: xText(context, size: 11, color: x.secondary)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, maxLines: 1, style: xText(context, size: 17, weight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}

/// A "› Title" disclosure like SwiftUI's DisclosureGroup.
class Disclosure extends StatelessWidget {
  const Disclosure({super.key, required this.title, required this.expanded, required this.onChanged, required this.child, this.titleSize = 13});
  final String title;
  final bool expanded;
  final ValueChanged<bool> onChanged;
  final Widget child;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => onChanged(!expanded),
          behavior: HitTestBehavior.opaque,
          child: Row(children: [
            AnimatedRotation(
              turns: expanded ? 0.25 : 0,
              duration: const Duration(milliseconds: 150),
              child: Icon(FluentIcons.chevron_right_med, size: 10, color: x.secondary),
            ),
            const SizedBox(width: 6),
            Text(title, style: xText(context, size: titleSize, weight: FontWeight.w500)),
          ]),
        ),
      ),
      if (expanded) child,
    ]);
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.text = ''});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 42, color: x.tertiary),
          const SizedBox(height: 10),
          Text(title, style: xText(context, size: 16, weight: FontWeight.w600)),
          if (text.isNotEmpty) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(text, textAlign: TextAlign.center, style: xText(context, color: x.secondary)),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Search field: magnifier + text, 200 wide, quaternary background.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.onChanged, this.controller});
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      child: TextBox(
        controller: controller,
        placeholder: t('Ara'),
        onChanged: onChanged,
        prefix: const Padding(padding: EdgeInsets.only(left: 8), child: Icon(FluentIcons.search, size: 12)),
      ),
    );
  }
}

/// Segmented control (Sırala: Boyut | Ad).
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.values, required this.labels, required this.value, required this.onChanged});
  final List<T> values;
  final List<String> labels;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final x = XColors.of(context);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: x.quaternary, borderRadius: BorderRadius.circular(7)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < values.length; i++)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => onChanged(values[i]),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                decoration: BoxDecoration(
                  color: values[i] == value ? (x.dark ? const Color(0xFF636366) : Colors.white) : null,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(labels[i], style: xText(context, size: 12, weight: FontWeight.w500)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A drawn Android phone (bezel gradient, punch-hole camera). Shows [screen]
/// when given, otherwise a brand-gradient screen with [icon].
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, this.screen, this.icon = FluentIcons.sync, this.width = 120, this.aspect = 2.05});
  final Widget? screen;
  final IconData icon;
  final double width;
  final double aspect; // height / width of the whole device

  @override
  Widget build(BuildContext context) {
    final h = width * aspect;
    final pad = width * 0.045;
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.2),
        gradient: const LinearGradient(
            colors: [Color(0xFF474747), Color(0xFF141414)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [
          BoxShadow(color: const Color(0x40000000), blurRadius: width * 0.24, offset: Offset(0, width * 0.05)),
        ],
      ),
      padding: EdgeInsets.all(pad),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(width * 0.16),
        child: Stack(fit: StackFit.expand, children: [
          if (screen != null)
            Container(color: Colors.black, child: screen)
          else
            Container(
              decoration: const BoxDecoration(gradient: Theme.brand),
              child: Icon(icon, size: width * 0.24, color: Colors.white.withValues(alpha: 0.9)),
            ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.only(top: width * 0.04),
              child: Container(
                width: width * 0.065,
                height: width * 0.065,
                decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Small battery glyph (SF "battery.75percent" look).
class BatteryGlyph extends StatelessWidget {
  const BatteryGlyph({super.key, required this.level, this.charging = false, this.color});
  final int level;
  final bool charging;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? XColors.of(context).primary;
    return SizedBox(
      width: 22,
      height: 13,
      child: CustomPaint(painter: _BatteryPainter(level, charging, c)),
    );
  }
}

class _BatteryPainter extends CustomPainter {
  _BatteryPainter(this.level, this.charging, this.color);
  final int level;
  final bool charging;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0.5, 1.5, s.width - 3.5, s.height - 3), const Radius.circular(3));
    canvas.drawRRect(body, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color.withValues(alpha: 0.7));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(s.width - 2.4, s.height / 2 - 2, 1.8, 4), const Radius.circular(1)),
        Paint()..color = color.withValues(alpha: 0.7));
    final w = (s.width - 7) * (level.clamp(0, 100) / 100);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(2.5, 3.5, w, s.height - 7), const Radius.circular(1.5)),
        Paint()..color = color);
    if (charging) {
      final path = Path()
        ..moveTo(s.width * 0.48, 2)
        ..lineTo(s.width * 0.3, s.height / 2 + 0.5)
        ..lineTo(s.width * 0.45, s.height / 2 + 0.5)
        ..lineTo(s.width * 0.38, s.height - 2)
        ..lineTo(s.width * 0.62, s.height / 2 - 0.5)
        ..lineTo(s.width * 0.47, s.height / 2 - 0.5)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  @override
  bool shouldRepaint(_BatteryPainter o) => o.level != level || o.charging != charging || o.color != color;
}
