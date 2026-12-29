import 'package:material_ui/material_ui.dart';

import '../platform/native_bridge.dart';

/// 外观模式：0 跟随系统 / 1 浅色 / 2 深色；本地持久化，无服务端接口。
class ThemeController extends ChangeNotifier {
  ThemeController({NativeBridge? bridge})
    : _bridge = bridge ?? const NativeBridge();

  final NativeBridge _bridge;
  int _mode = 0;

  int get mode => _mode;

  ThemeMode get themeMode {
    switch (_mode) {
      case 1:
        return ThemeMode.light;
      case 2:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> init() async {
    try {
      final saved = await _bridge.getThemeMode();
      if (saved >= 0 && saved <= 2 && saved != _mode) {
        _mode = saved;
        notifyListeners();
      }
    } catch (_) {
      // 读取本地偏好失败时保持跟随系统。
    }
  }

  Future<void> setMode(int mode) async {
    final next = mode.clamp(0, 2);
    if (next == _mode) return;
    _mode = next;
    notifyListeners();
    try {
      await _bridge.setThemeMode(next);
    } catch (_) {
      // 持久化失败不影响本次外观切换。
    }
  }
}
