import 'package:flutter/services.dart';

import '../l10n.dart';
import 'live_screen.dart';

/// Talks to the Windows runner (windows/runner/flutter_window.cpp) to open
/// the detached live screen window and to pin a window on top.
abstract final class WindowChannel {
  static const _ch = MethodChannel('xrecover/window');
  static void Function()? onLiveClosed;

  static void init() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'liveClosed') {
        LiveScreen.instance.detached = false;
        onLiveClosed?.call();
      }
      return null;
    });
  }

  static Future<bool> openLive(String serial, String title) async {
    try {
      return await _ch.invokeMethod<bool>('openLive', {'serial': serial, 'title': title, 'lang': currentLang.code}) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> closeLive() async {
    try {
      await _ch.invokeMethod('closeLive');
    } on MissingPluginException {
      // not supported on this platform
    }
  }

  /// Closes the window this engine runs in (pop-out → back to the panel).
  static Future<void> closeSelf() async {
    try {
      await _ch.invokeMethod('closeSelf');
    } on MissingPluginException {
      // not supported on this platform
    }
  }

  static Future<void> setTitle(String title) async {
    try {
      await _ch.invokeMethod('setTitle', {'title': title});
    } on MissingPluginException {
      // not supported on this platform
    }
  }

  /// Locks the window's aspect: client = content (aspect w/h) + extra px.
  static Future<void> setAspect(double aspect, double extraW, double extraH) async {
    try {
      await _ch.invokeMethod('setAspect', {'aspect': aspect, 'extraW': extraW, 'extraH': extraH});
    } on MissingPluginException {
      // not supported on this platform
    }
  }

  static Future<void> setTopmost(bool on) async {
    try {
      await _ch.invokeMethod('setTopmost', on);
    } on MissingPluginException {
      // not supported on this platform
    }
  }
}
