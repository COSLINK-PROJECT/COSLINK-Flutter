import 'package:flutter/widgets.dart';

import '../auth/auth_controller.dart';
import 'points_controller.dart';
import 'theme_controller.dart';

/// 应用级依赖注入：账号、外观与积分签到控制器；任一 Notifier 变化都会重建依赖方。
class AppScope extends InheritedNotifier<Listenable> {
  AppScope({
    super.key,
    required this.auth,
    required this.theme,
    PointsController? points,
    required super.child,
  }) : points = points ?? PointsController(),
       super(notifier: Listenable.merge([auth, theme, ?points]));

  final AuthController auth;
  final ThemeController theme;
  final PointsController points;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope 未挂载：请将页面放在 CoslinkApp 之下');
    return scope!;
  }
}

extension AppScopeContext on BuildContext {
  AuthController get auth => AppScope.of(this).auth;

  ThemeController get theme => AppScope.of(this).theme;

  PointsController get points => AppScope.of(this).points;
}
