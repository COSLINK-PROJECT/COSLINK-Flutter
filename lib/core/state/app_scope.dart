import 'package:flutter/widgets.dart';

import '../auth/auth_controller.dart';
import 'theme_controller.dart';

/// 应用级依赖注入：账号控制器与外观控制器；任一 Notifier 变化都会重建依赖方。
class AppScope extends InheritedNotifier<Listenable> {
  AppScope({
    super.key,
    required this.auth,
    required this.theme,
    required super.child,
  }) : super(notifier: Listenable.merge([auth, theme]));

  final AuthController auth;
  final ThemeController theme;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope 未挂载：请将页面放在 CoslinkApp 之下');
    return scope!;
  }
}

extension AppScopeContext on BuildContext {
  AuthController get auth => AppScope.of(this).auth;

  ThemeController get theme => AppScope.of(this).theme;
}
