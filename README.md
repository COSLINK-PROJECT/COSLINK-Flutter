# COSLINK-Flutter

COSLINK 的 Flutter 最小骨架，面向 Android 端验证新的跨端技术栈。当前版本完成了五个主栏目、酷安风格液态玻璃悬浮底栏，以及社区动态 / 动态详情 / 评论的真实接口展示。

## 当前效果

- **首页**：COSLINK 深绿主视觉、服务市场入口、PHP API 实时健康检查。
- **社区**：从本地 PHP API 读取动态列表，支持搜索、下拉刷新、动态详情与评论列表。
- **服务 / 消息 / 我的**：高完成度的页面占位，明确标记下一步要接入的能力。
- **底部导航**：首页 / 社区 / 服务 / 消息 / 我的五栏悬浮液态玻璃底栏，使用真实背景模糊、流动色场、高光镜片与弹性位移。
- **详情页**：通过独立路由打开，自动隐藏主壳底栏，底部保留评论输入占位。

## 接口映射

默认 API 地址：

```text
http://10.0.2.2:8000/api/v1
```

按 `AGENTS.md`，APKSim / Android 模拟器优先使用 `10.0.2.2`。当传输层无法连接时，开发环境会再尝试 `http://127.0.0.1:8000/api/v1` 作为兜底；两者都失败时页面会显示实际错误，不会假装已连通。可在构建时通过 `--dart-define=COSLINK_API_BASE=...` 覆盖主地址。

| 页面 | 方法 | 路径 | 状态 |
| --- | --- | --- | --- |
| 首页健康检查 | GET | `/health` | 已真实调用 |
| 社区动态列表 | GET | `/community/posts?page=1` | 已真实调用 |
| 动态详情 | GET | `/community/posts/{id}` | 已真实调用 |
| 评论列表 | GET | `/community/posts/{id}/comments?page=1` | 已真实调用 |
| 发布 / 登录 / 点赞写入 / 评论写入 / 举报提交 | - | - | 当前为交互占位，下一步接入 |

详情页的点赞切换目前只修改本地 UI 状态，并明确提示“写接口将在后续接入”。

## 目录结构

```text
lib/
  main.dart                         应用入口
  app.dart                          MaterialApp、主题与系统栏样式
  core/
    api/api_client.dart             Dart HttpClient 封装、超时与错误转换
    models/community_models.dart    社区接口模型
    theme/coslink_theme.dart        COSLINK 设计色板与 ThemeData
    utils/format.dart               相对时间、头像首字
  features/
    shell/main_shell.dart           五栏 IndexedStack + 悬浮底栏
    home/home_screen.dart           首页与健康检查
    community/                      社区、动态详情与动态/评论组件
    services/services_screen.dart   服务占位页
    messages/messages_screen.dart   消息占位页
    profile/profile_screen.dart     我的占位页
  shared/widgets/
    liquid_glass_bottom_bar.dart    液态玻璃五栏导航
    data_image.dart                 Data URL / 网络图片解码与显示
    state_views.dart                通用标题、空状态、错误卡片、骨架屏
    author_avatar.dart              作者渐变首字头像
```

架构采用轻量分层：`core` 负责网络、模型、主题和工具；`features` 按功能独立分目录；`shared` 放复用组件。最小骨架只使用 Flutter 自带能力与 `StatefulWidget`，没有引入第三方状态管理或 UI 依赖，便于后续按需要演进到 Riverpod / Bloc。

## 本地开发

Flutter SDK 安装位置：

```text
/Volumes/Samsung/vibetools/flutter
```

```sh
cd /Volumes/Samsung/VibeCoding/COSLINK/COSLINK-Flutter
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check pub get
```

热重载调试（需连接设备或模拟器）：

```sh
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check run
```

## 构建 APK

确保本地 PHP API 正在 `127.0.0.1:8000` 监听，然后：

```sh
cd /Volumes/Samsung/VibeCoding/COSLINK/COSLINK-Flutter
JAVA_HOME=/opt/homebrew/opt/openjdk@21 \
ANDROID_HOME=$HOME/Library/Android/sdk \
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check build apk --release
```

产物：

```text
build/app/outputs/flutter-apk/app-release.apk
```

APKSim 调试时复制到：

```text
/Volumes/Samsung/vibetools/apksim-mcp/apps/
```

并使用 `launch` 的 `window: true` 打开窗口。当前 release 构建使用模板调试签名，仅用于本地演示，正式发布前需要配置独立签名。

> **APKSim 渲染说明**：`AndroidManifest.xml` 中通过 `io.flutter.embedding.android.EnableImpeller=false` 关闭了 Impeller，改用 Skia GL 渲染。当前 APKSim 版本（0.109.0）在 Impeller OpenGLES 下只呈现首帧，后续交互画面不会刷新；改用 Skia 后窗口与截图可实时跟随交互更新。迁回真机发布前可移除该 meta-data 重新评估 Impeller。

## 验证命令

```sh
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check analyze

FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check test
```

## 下一步

1. 接入登录 / 注册、Token 持久化与游客身份切换。
2. 对齐 PHP 社区写接口：发布动态、点赞、评论、删除、举报。
3. 接入服务市场：分类列表、服务详情、预约、订单与评价。
4. 接入消息会话与通知列表。
5. 研究 Flutter 原生代码热更新边界；页面逻辑热重载仅适合开发期，正式发布仍按商店规则执行。若以后需要线上热更新，可评估 Shorebird 或自建方案，但当前尚未实现。

## 仓库

组织：<https://github.com/COSLINK-PROJECT>
