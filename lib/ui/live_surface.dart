import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:fluent_ui/fluent_ui.dart';

import '../services/scrcpy.dart';

/// Shows the live frame and forwards mouse/keyboard to the phone:
/// click/drag = touch, wheel = scroll, right click = Back, middle = Home,
/// typing = text, Enter/Backspace/arrows/Esc = keys, Ctrl+A/C/V/X = Ctrl keys.
class LiveSurface extends StatefulWidget {
  const LiveSurface({super.key, required this.client, required this.image});
  final ScrcpyClient client;
  final ui.Image image;

  @override
  State<LiveSurface> createState() => _LiveSurfaceState();
}

class _LiveSurfaceState extends State<LiveSurface> {
  final focus = FocusNode(debugLabel: 'live-surface');
  bool down = false;

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  static final _keys = {
    LogicalKeyboardKey.enter: AKey.enter,
    LogicalKeyboardKey.numpadEnter: AKey.enter,
    LogicalKeyboardKey.backspace: AKey.del,
    LogicalKeyboardKey.delete: AKey.forwardDel,
    LogicalKeyboardKey.tab: AKey.tab,
    LogicalKeyboardKey.escape: AKey.back,
    LogicalKeyboardKey.arrowUp: AKey.dpadUp,
    LogicalKeyboardKey.arrowDown: AKey.dpadDown,
    LogicalKeyboardKey.arrowLeft: AKey.dpadLeft,
    LogicalKeyboardKey.arrowRight: AKey.dpadRight,
    LogicalKeyboardKey.home: AKey.moveHome,
    LogicalKeyboardKey.end: AKey.moveEnd,
    LogicalKeyboardKey.pageUp: AKey.pageUp,
    LogicalKeyboardKey.pageDown: AKey.pageDown,
  };

  KeyEventResult _onKey(KeyEvent e) {
    final c = widget.client;
    final code = _keys[e.logicalKey];
    if (code != null) {
      if (e is KeyDownEvent) c.keycode(code, down: true);
      if (e is KeyRepeatEvent) c.keycode(code, down: true, repeat: 1);
      if (e is KeyUpEvent) c.keycode(code, down: false);
      return KeyEventResult.handled;
    }
    final hw = HardwareKeyboard.instance;
    if (hw.isControlPressed && !hw.isShiftPressed) {
      final label = e.logicalKey.keyLabel.toLowerCase();
      if (label.length == 1 && label.codeUnitAt(0) >= 97 && label.codeUnitAt(0) <= 122) {
        final akey = AKey.a + label.codeUnitAt(0) - 97;
        if (e is KeyDownEvent) c.keycode(akey, down: true, meta: 0x3000);
        if (e is KeyUpEvent) c.keycode(akey, down: false, meta: 0x3000);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    final ch = e.character;
    if ((e is KeyDownEvent || e is KeyRepeatEvent) && ch != null && ch.isNotEmpty && ch.codeUnitAt(0) >= 32) {
      c.text(ch);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;
    return LayoutBuilder(builder: (context, box) {
      // The frame is shown with BoxFit.contain; compute its rect.
      final iw = widget.image.width.toDouble(), ih = widget.image.height.toDouble();
      final scale = (box.maxWidth / iw) < (box.maxHeight / ih) ? box.maxWidth / iw : box.maxHeight / ih;
      final dw = iw * scale, dh = ih * scale;
      final ox = (box.maxWidth - dw) / 2, oy = (box.maxHeight - dh) / 2;
      (int, int) map(Offset o) => (
            ((o.dx - ox) / dw * c.width).round().clamp(0, c.width - 1),
            ((o.dy - oy) / dh * c.height).round().clamp(0, c.height - 1),
          );
      return Focus(
        focusNode: focus,
        onKeyEvent: (_, e) => _onKey(e),
        child: Listener(
          onPointerDown: (e) {
            focus.requestFocus();
            if (e.buttons & kSecondaryMouseButton != 0) {
              c.backOrScreenOn();
            } else if (e.buttons & kMiddleMouseButton != 0) {
              c.pressKey(AKey.home);
            } else {
              down = true;
              final (x, y) = map(e.localPosition);
              c.touch(0, x, y);
            }
          },
          onPointerMove: (e) {
            if (!down) return;
            final (x, y) = map(e.localPosition);
            c.touch(2, x, y);
          },
          onPointerUp: (e) {
            if (!down) return;
            down = false;
            final (x, y) = map(e.localPosition);
            c.touch(1, x, y);
          },
          onPointerSignal: (e) {
            if (e is PointerScrollEvent) {
              final (x, y) = map(e.localPosition);
              c.scroll(x, y, -e.scrollDelta.dx / 50, -e.scrollDelta.dy / 50);
            }
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: RawImage(image: widget.image, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
          ),
        ),
      );
    });
  }
}
