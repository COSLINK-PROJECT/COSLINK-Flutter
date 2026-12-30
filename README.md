# COSLINK-Flutter

COSLINK 的 Flutter 移动端客户端（Android 优先），由原 Kotlin/Jetpack Compose 客户端迁移而来。当前版本覆盖账号、个人资料、创作者入驻、服务市场、创作者服务管理、档期、预约与评价、通知、私信、社区 2.5（推荐/关注/多图/视频/话题/关联创作者/收藏/回复/拉黑/用户主页）与外观主题，并保留液态玻璃五栏导航与独立详情页路由。

## 功能清单

| 模块 | 能力 | 对应接口 |
| --- | --- | --- |
| 首页 | 品牌主视觉、服务市场与商品市场入口、PHP API 健康检查（实时 `LIVE/OFFLINE` 与请求 ID） | `GET /health` |
| 认证 | 邮箱或手机号注册（邮箱/短信验证码）、密码登录、验证码登录、找回密码、会话恢复、401 单飞刷新轮换、退出、退出其他设备、修改密码、登录设备管理、账号注销；Token 通过 Android Keystore AES-GCM 加密持久化，Keystore 不可用时降级为仅内存会话并提示 | `POST /auth/email/send`、`POST /auth/sms/send`、`/auth/register`、`/auth/login`、`/auth/password/reset`、`/auth/refresh`、`/auth/logout`、`/auth/password`、`/auth/logout-others`、`GET /auth/sessions`、`DELETE /auth/sessions/{id}`、`POST /auth/deactivate`、`GET /users/profile` |
| 我的 | 游客内嵌登录/注册/验证码登录/找回密码表单；已登录展示头像、昵称、邮箱或手机号、城市、简介、认证状态；编辑资料（昵称/城市/简介/头像上传或移除）；设置（跟随系统/浅色/深色外观、登录设备逐个撤销与退出其他设备、隐私设置、修改密码、注销账号） | `GET/POST /users/profile`、`PUT /users/me`、`GET /users/privacy`、`PUT /users/privacy`；账号接口见上 |
| 创作者中心 | 六种身份入驻申请（作品图上传）、审核记录、驳回后修改重提、通过后查看公开主页/编辑资料/发布服务；入口：我的服务、我的档期、接单管理、收到的评价 | `POST /creators/apply`、`GET/PUT /creators/me`、`GET /creators/{id}` |
| 商品 | 首页「逛逛商品市场」进入；分类、城市、关键词、交易方式、价格区间、排序与分页；详情多图、收藏与联系卖家；「我的」可管理商品与收藏 | `GET /products/categories`、`GET/POST /products`、`GET/PUT/DELETE /products/{id}`、`GET /products/mine`、`POST /products/{id}/submit`、`POST /products/{id}/offline`、`POST /products/{id}/images`、`DELETE /products/{id}/images/{imageId}`、`POST/DELETE /products/{id}/favorite`、`GET /products/favorites/mine`、`POST /conversations` |
| 服务市场 | 公开浏览：分类筛选、城市、价格区间（元→分）、排序（最新/价格升/降）、分页；服务详情（封面、案例图集、服务范围/方式、套餐、评分汇总与最新评价、收藏按钮、查看全部评价）与公开创作者主页（含评分）；「找创作者」按身份/城市搜索；登录后「收藏的服务」分页列表；从套餐进入预约 | `GET /services/categories`、`GET /services`、`GET /services/{id}`、`GET /services/{id}/reviews`、`GET /services/{id}/favorite`、`POST/DELETE /services/{id}/favorite`、`GET /services/favorites`、`GET /creators`、`GET /creators/{id}` |
| 创作者服务 | 我的服务：草稿/审核中/已发布/已驳回/已下架；创建/编辑 1–5 个套餐的服务与服务范围、上传/删除封面、管理最多 6 张案例图（仅草稿/驳回/下架可改）、提交审核、重新提交、下架 | `GET /services/mine`、`POST /services`、`PUT /services/{id}`、`POST /services/{id}/submit\|offline`、`POST/DELETE /services/{id}/cover`、`GET/POST /services/{id}/images`、`DELETE /services/{id}/images/{imageId}` |
| 档期 | 设置通用或绑定服务的可预约时段（日期+时间+15–1440 分钟，本地时区转带偏移 ISO 8601）、查看占用与预约编号、已占用不可删除 | `GET /schedules/mine`、`POST /schedules`、`DELETE /schedules/{id}`、`GET /creators/{profileId}/schedules` |
| 预约 | 选择套餐与公开档期、联系人/电话/备注校验、幂等键创建、409 自动刷新档期；我的预约/接单管理、7 种状态筛选、分页、详情快照与时间线、按身份与状态展示可执行动作（接受/拒绝/取消/开始/完成/争议）、每动作独立幂等键重试、预约内「联系对方」；已完成预约可评价（1–5 星 + 1–500 字、幂等键重试、409/404 自动刷新详情） | `POST /bookings`、`GET /bookings`、`GET /bookings/{id}`、`POST /bookings/{id}/accept\|reject\|cancel\|start\|complete\|dispute`、`POST /bookings/{id}/reviews` |
| 评价 | 预约详情：服务完成后客户提交 1–5 星评价（内容 1–500 字、幂等键、失败保留输入、409/404 重新拉取）；已评价展示星级/内容/时间与「已公开展示 / 已被平台隐藏（原因）」状态，时间线记录评价；创作者中心「收到的评价」：公开评分汇总、全部收到条数、隐藏原因与分页加载；通知新增 `booking_reviewed` / `review_moderation` 标签 | `POST /bookings/{id}/reviews`、`GET /creators/me/reviews` |
| 通知 | 通知中心：全部 / 互动 / 预约 / 系统分类与分类未读角标、未读总数、单品/全部标为已读、分页、刷新；点击先标已读再按目标跳转：预约详情、社区动态详情、关注者私信（关注通知）；互动/系统/举报处理等服务端原因原样展示 | `GET /notifications?page=&category=`、`POST /notifications/read` |
| 私信 | 会话列表（未读汇总、99+ 徽标、最后消息预览含「[图片]」、分页、实时刷新）；全屏聊天：图片消息（相册选图、可选说明、私有接口按成员权限读取、点击放大）、文本 1–2000 码点、`before_id` 加载更早、已读状态（自己最新消息显示已读/未读，`through_id` 分段回执，仅会话在前台时提交）、WebSocket 实时推送 + REST 补偿 + 断线回退轮询 | `GET /conversations`、`POST /conversations`、`GET/POST /conversations/{id}/messages`、`GET /conversations/{id}/messages/{messageId}/image`、`POST /conversations/{id}/read`、`WS /ws` |
| 关注与私信入口 | 公开创作者主页展示粉丝数与关注态，支持关注/取消关注（登录后操作，游客展开内嵌登录卡片，幂等）、「私信 TA」创建或复用会话进入聊天；对端关闭私信时提示服务端原因 | `GET /creators/{id}`、`POST/DELETE /users/{id}/follow`、`POST /conversations` |
| 社区 | 推荐/最新/关注/我的四栏与话题筛选；发布与编辑五种类型（图文/视频/作品展示/服务动态/活动）：标题、正文、话题（≤5）、关联创作者（≤5）、0–9 图（`images[]`）或 1 个视频（选择视频+可选封面，≤20MB；`video_player` 内嵌播放）；详情：关注/取消、点赞、收藏、回复/删除评论、编辑/删除动态、拉黑/解除、版权投诉（`category=copyright`）、关联创作者跳转；用户主页（作品、粉丝/关注数、关注/拉黑）、我的收藏、黑名单；游客只读并在操作处内嵌登录 | `GET /community/posts\|feed\|following\|mine\|favorites\|blocks\|topics\|creators`、`GET /community/posts/{id}`、`GET /community/users/{id}`、`GET /community/users/{id}/posts`、`POST /community/posts`、`PUT/DELETE /community/posts/{id}`、`POST/DELETE /community/posts/{id}/like\|favorite`、`POST /community/posts/{id}/creators`、`POST/DELETE /community/users/{id}/block`、`POST/DELETE /users/{id}/follow`、评论与举报接口 |

商品市场与服务市场分开，商品和漫展均通过首页进入，不新增底栏。
首页 → 漫展日历：按城市、时间浏览，查看地点、地图、主办方和官方链接。登录后可收藏、提交和编辑；我的 → 我的漫展可查看审核结果和收藏。用户提交通过审核后仍标为「用户提交」。需要后端迁移 `011_exhibitions.sql`。

## 设计系统（纸墨青）

- 规范与令牌：[DESIGN.md](DESIGN.md)、`lib/core/theme/coslink_theme.dart`。
- 心理模型：暖纸底 `#F7F7F2`、白纸面、墨色标题、灰绿说明，只用深青 `#1B5147` 一个强调色；内容优先于容器，靠留白、字号与发丝线建立层级，去除装饰性渐变、发光与图标底块。
- 间距 4/8 基数（8/12/16/24/32/48），圆角按角色固定（控件 12、卡片 18、媒体 16、胶囊 999），阴影只用于底栏/浮层。
- 动效：按压 120ms、状态 180ms、面板 260ms、页面 420ms，缓动 `cubic-bezier(.22,.8,.2,1)`；尊重系统「减少动态效果」设置。
- 响应式：<840 为单列 + 悬浮五栏；≥840 切换为左侧导航轨，正文列收敛到 760/720 宽，详情页保持 44+ 触控区与安全区。
- 页面预览（不随默认测试运行）：`SHOT_DIR=/tmp/shots flutter test tool/design_preview_test.dart`；`SHOT_DARK=1` 生成深色主题截图（需本机 `/tmp/NotoSansSC.ttf` 或 `PREVIEW_CJK_FONT` 提供中文字体）。

## 技术架构

```text
lib/
  main.dart / app.dart           入口与 AppScope（账号 + 外观控制器）、亮/暗主题
  core/
    api/api_client.dart          HttpApi（JSON/multipart、信封解析、多地址回退）、ApiException/TransportException、failureMessage、MultipartFile/Form
    auth/
      session_store.dart         SecureSessionStore（MethodChannel → Android Keystore AES-GCM）/ MemorySessionStore（测试）
      auth_repository.dart       令牌持久化、单飞刷新、401 重放、公开读匿名降级、multipart 重放
      auth_controller.dart       AccountState 与登录/注册/资料/密码/创作者申请等动作（对齐 Android AuthViewModel）
    state/
      app_scope.dart             InheritedNotifier 注入 AuthController / ThemeController
      theme_controller.dart      外观模式（0 跟随系统 / 1 浅色 / 2 深色），本地持久化
    models/                      user / creator_models / service_models / product_models / community_models
    repositories/creator_repository.dart
    utils/                       format（金额/码点/时间/档期 ISO）、json_utils（安全解析）
    theme/coslink_theme.dart     纸墨青设计令牌（颜色/间距/圆角/动效/断点）与亮暗主题、组件样式
    platform/native_bridge.dart  pickImage / 加密会话 / 外观偏好 MethodChannel 封装
  features/
    shell/                       IndexedStack + 悬浮五栏胶囊（宽屏改为左侧导航轨）
    home/ community/ products/ services/ creators/ bookings/ notifications/ messages/ profile/ settings/ auth/
  shared/widgets/                DetailScaffold/CoslinkPage/AppTextField/BrandHeroCard、editorial（SectionHeader/PaperPanel/SoftTag/PressScale）、PhotoPicker/PhotoPreview、RemoteOrDataImage、状态视图、AuthorAvatar、液态玻璃底栏
android/app/src/main/kotlin/.../MainActivity.kt
                                 coslink/native 通道：Keystore AES-GCM（AAD 绑定 API origin）、系统相册选图（本地最长边 1800、JPEG 质量 90/75/55、≤2MB）、外观偏好
```

- 状态管理不引入第三方依赖：`AuthController` / `ThemeController` 为 `ChangeNotifier`，通过 `AppScope`（`InheritedNotifier`）注入；详情页用根 `Navigator.push` 覆盖全屏，天然隐藏底栏。
- 网络层只有 `dart:io HttpClient`：先试 `COSLINK_API_BASE`（默认 `http://10.0.2.2:8000/api/v1`），传输失败回退 `http://127.0.0.1:8000/api/v1`；HTTP 业务错误直接抛出并透传服务端中文 `message`。
- 与 Android 端一致：`Authorization: Bearer`、`X-Platform: android`、`Idempotency-Key`（预约创建与状态动作）、`price_fen` 整数分、字段/枚举大小写逐字兼容、时间 ISO 8601 UTC 展示转本地时区。

## 关键行为

- **商品浏览**：公开读使用 `optional()`；游客收藏或联系卖家时展开登录，登录后重载详情。收藏以接口返回的状态和计数为准，已下架商品不会出现在收藏列表。联系卖家通过 `peer_id` 创建或复用会话，只预填一次可编辑的草稿，不自动发送。
- **发布商品**：登录即可发布。价格按整数分传输，留空面议；城市为精确匹配的文本，交易方式与审核状态使用字符串枚举。先保存草稿，再逐张上传 JPEG（最多 5 张，首图为封面；服务端存储为 BLOB 并返回 data URL）。上传失败可在当前页面重试，已确认的图片不再上传。提交至少需要一张图，待审核只读；修改已发布商品将转草稿，需重新提交。审核与下架说明在「我的商品」查看，相关通知不自动跳转。

- **会话与刷新**：`AuthRepository` 在 401 时串行单飞调用 `POST /auth/refresh`（一次性 refresh token 只轮换一次），并以新令牌重放原请求一次；并发请求等待同一次刷新结果。刷新或重试仍 401 时清除本机会话；刷新遇到网络错误时保留会话以便重试。公开读（社区）使用 `optional()`，失效令牌自动降级匿名。
- **加密会话**：`SecureSessionStore` 通过 `coslink/native` 调用 `MainActivity` 的 AndroidKeyStore AES/GCM 实现，AAD 绑定 API origin；写入失败（如模拟器无 Keystore）不落明文，改为仅内存会话并在「我的」页提示 `temporary`。退出/改密时同步清理本地记录。
- **账号与设备（2.1）**：登录支持邮箱/手机号 + 密码，以及验证码登录（手机号默认短信、可切邮箱）；注册、验证码登录、找回密码共用六位验证码，发送后本地 `EMAIL_DRIVER=file` / `SMS_DRIVER=file` 分别写入 PHP `runtime/mail`、`runtime/sms`。注册/登录/刷新携带 `X-Device-Name` 与 `X-Platform`，服务端记录设备；设置页列出当前账号有效会话（当前设备标记、设备名/平台/IP/最近活跃/登录时间），可逐个撤销或「退出其他设备」，当前设备撤销会被服务端拒绝（422）。隐私设置两项：关闭「允许他人向我发起新私信」后他人新建会话返回 422「对方未开放私信」，已有会话和预约联系不受影响；开启「在创作者主页公开个人城市」后公开主页显示「所在城市」，服务城市始终展示。注销账号须输入当前密码并二次确认，成功后服务端匿名化资料、释放邮箱/手机号并撤销全部会话，本地清除登录态；原邮箱/手机号可重新注册；密码错误保留登录并展示服务端说明。

- **幂等**：创建预约与每个预约状态动作都生成 `Idempotency-Key`。表单/选择变化时轮换；同参数重试、401 重放复用同一键；409/404 后清除该动作键并刷新详情。创建预约 409 时刷新公开档期。
- **通知**：`NotificationPage` 解析 `unread_counts` 与 `category`，`NotificationItem` 兼容旧响应的 `booking_id` 跳转兜底并携带 `actor`/`target_type`/`target_id`。分类切换会重新拉取第一页；已读回执返回 `{updated, unread, unread_counts}`，面板据此同步总未读与分类角标。标签保留社区/漫展/评价已有映射（`community_like` 社区点赞、`community_comment` 社区评论、`follow` 新增关注、`booking_reviewed` 收到评价、`review_moderation` 评价处理）。
- **对话**：聊天页前台（`resumed`）优先使用 `InboxEvents`（WebSocket 只读提示，握手带 Bearer 令牌，断线指数退避重连，前台每 15 秒触发补偿），收到 `message.received`/`message.read`/`conversation.updated` 后通过 REST 拉取最新一页并按 id 去重升序合并；WebSocket 不可用或断线时仍每 6 秒短轮询，聊天页轮询节流为连接正常时每 60 秒兜底一次；上滑/按钮用 `before_id` 加载更早；仅当对方最新消息 id 大于已回执值且会话在前台时调用 `/read`（携带 `through_id`）；轮询失败静默，手动刷新/发送失败展示错误。WebSocket 地址默认由 API 地址推导（http→ws 同主机 `:8081/ws`），真机/反代可用 `--dart-define=COSLINK_WS_URL=ws://host/ws` 覆盖；关闭实时服务不影响消息与通知可用性。
- **图片**：接口返回的封面/社区图是 `data:image/jpeg;base64,...`（新图存私有对象文件，旧图兼容 BLOB），头像字段为 base64；选图经 Android 原生压缩为 JPEG（最长边 1800、≤2MB），上传为 multipart（`avatar` / `evidence` / `image` / 社区 `images[]`）。调试构建或 `--dart-define=COSLINK_DEBUG_SAMPLES=true` 时提供「调试示例图」与「调试示例视频」（`assets/sample.jpg`、`assets/sample_video.mp4`，供 APKSim 无系统相册场景）。
- **关注与私信**：公开创作者主页使用 `optional()` 读取，登录时带令牌返回 `followed_by_me`；关注/取消关注调用幂等接口并以响应更新关注态与粉丝数；登录态变化后自动重拉主页；游客点击关注/私信会展开内嵌 `AuthForm`，登录成功后收起并刷新。
- **社区 2.5**：游客只读（仅推荐/最新），登录写入；关注、我的、收藏、拉黑等操作未登录时展开内嵌 `AuthForm`，登录成功后自动重拉；举报弹窗支持「版权投诉」（`category=copyright`）与普通举报，422/409 保留弹窗展示服务端原因；回复统一挂在根评论下并显示「回复 @昵称」，删除父评论按 `removed_ids` 级联移出；拉黑后隐藏作者内容并禁止互动，黑名单页可解除；列表刷新/分页/滚动位置保持；内容只由客户端提交正文、图片与视频，不支持外链贴图。
- **图片**：接口返回的封面/社区图是 `data:image/jpeg;base64,...`（新图存私有对象文件，旧图兼容 BLOB），头像字段为 base64；选图经 Android 原生压缩为 JPEG（最长边 1800、≤2MB），上传为 multipart（`avatar` / `evidence` / `image` / 社区 `images[]`）。调试构建或 `--dart-define=COSLINK_DEBUG_SAMPLES=true` 时提供「调试示例图」与「调试示例视频」（`assets/sample.jpg`、`assets/sample_video.mp4`，供 APKSim 无系统相册场景）。
- **媒体与视频**：图片仍以 JPEG Data URL 返回，多图以 `media[]` 展示九宫格并支持全屏缩放；视频为 `GET /community/media/{id}`（Range 流），详情页用 `video_player` 内嵌播放并显示封面/时长，播放失败保留封面提示；发布时多图走 `images[]`、视频走 `video` + 可选 `cover`。`assets/sample_video.mp4` 仅用于调试示例视频。
- **外观**：设置页可选跟随系统/浅色/深色，持久化到本地偏好；所有新页面使用 `Theme.of(context).colorScheme`，视觉规范见 [DESIGN.md](DESIGN.md)（暖纸底 + 墨色文字 + 单一深青强调色、8px 间距刻度、卡片 18 / 控件 12 / 媒体 16 圆角、按角色取 token；宽屏 ≥840 切换为左侧导航轨，手机保留悬浮五栏胶囊）。

## 本地开发与运行

要求：Flutter SDK（`/Volumes/Samsung/vibetools/flutter`，Dart 3.14+）、JDK 21、Android SDK（compileSdk 由 Flutter 提供），本地 PHP API 0.7.0 及以上。实时推送为可选：后端启动 `php scripts/ws.php start`（默认 `ws://127.0.0.1:8081/ws`）；未启动时客户端自动回退短轮询，图片消息、关注、通知与已读不受影响。

```sh
cd /Volumes/Samsung/VibeCoding/COSLINK/COSLINK-Flutter
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check pub get
```

先按 [PHP 说明](https://github.com/COSLINK-PROJECT/COSLINK-server-tp#本地启动) 启动后端（`127.0.0.1:8000`），然后：

```sh
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check run
```

默认 API 地址为 `http://10.0.2.2:8000/api/v1`（模拟器）；真机或 APKSim 可用 `--dart-define=COSLINK_API_BASE=...` 覆盖。开发环境 `EMAIL_DRIVER=file` 时，验证码写入 PHP 项目的 `runtime/mail/<小写邮箱 SHA-256>.txt`，10 分钟内有效。

## 构建 APK（APKSim 联调）

```sh
cd /Volumes/Samsung/VibeCoding/COSLINK/COSLINK-Flutter
JAVA_HOME=/opt/homebrew/opt/openjdk@21 ANDROID_HOME=$HOME/Library/Android/sdk \
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check build apk --release \
  --dart-define=COSLINK_API_BASE=http://127.0.0.1:8000/api/v1 \
  --dart-define=COSLINK_DEBUG_SAMPLES=true
```

产物：`build/app/outputs/flutter-apk/app-release.apk`；复制到 `/Volumes/Samsung/vibetools/apksim-mcp/apps/` 后用 APKSim 的 `launch`（`window: true`）打开。当前 release 使用模板调试签名，仅用于本地演示，正式发布前需配置独立签名。

> **APKSim 渲染说明**：`AndroidManifest.xml` 中通过 `io.flutter.embedding.android.EnableImpeller=false` 关闭了 Impeller，改用 Skia GL 渲染。当前 APKSim 版本（0.109.0）在 Impeller OpenGLES 下只呈现首帧，后续交互画面不会刷新；改用 Skia 后窗口与截图可实时跟随交互更新。迁回真机发布前可移除该 meta-data 重新评估 Impeller。

## 验证命令

商品专项：`flutter --no-version-check test test/products_test.dart`，使用 FakeTransport 验证模型、请求、游客登录、筛选分页、收藏、私信草稿、发布上传重试与审核状态操作。

```sh
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check analyze

FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
PUB_HOSTED_URL=https://pub.flutter-io.cn \
/Volumes/Samsung/vibetools/flutter/bin/flutter --no-version-check test
```

单元测试覆盖：金额/码点/时间/档期 ISO 格式化、核心模型解析、multipart 编码、`AuthRepository`（并发 401 单飞刷新、重放、多地址回退、上传重放、公开读匿名降级、临时会话、改密/登出清理）、`CreatorRepository`（含创作者资料修改与错误透传）、`AuthController` 创作者资料更新，以及各功能仓库的请求方法/查询参数/幂等头/错误透传（使用 `test/support/fake_transport.dart` 的进程内替身，不发真实网络请求）。`test/widget_test.dart` 覆盖液态玻璃底栏切换、社区模型与时间格式化。2.8 额外覆盖：`test/notifications_test.dart`（通知分类/标签/actor 与跳转目标兼容、回执与分类未读）、`test/follow_test.dart`（关注/取关请求与校验）、`test/messages_test.dart`（图片消息 multipart、私有图片读取与 `through_id` 回执）、`test/messaging_ui_test.dart`（通知面板分类筛选与已读、关注通知打开会话、互动通知进入动态详情、创作者主页关注/取关/私信与游客内嵌登录）。

可选真机/真后端联调：`tool/inbox_live_test.dart` 会在隔离测试库上使用两个真实账号验证「发图片 → 实时收到 → 成员读取图片 → 已读回执 → 点赞通知 → 分类已读」。运行前先启动测试后端与 WebSocket，并设置 `TEST_PORT`、`INBOX_USER_A`、`INBOX_USER_B`、`INBOX_TEST_PASSWORD`（测试账号密码），以及 `--dart-define=COSLINK_WS_URL=ws://127.0.0.1:<WS端口>/ws`；普通 `flutter test` 不会执行该文件。

## 目录约定

- 一个功能一个目录：`lib/features/<功能>/` 放页面、模型与仓库；跨功能跳转直接通过固定构造函数的页面 Widget（`ProfileScreen`、`ServicesScreen` 等），不引入集中路由表。
- `core/` 与 `shared/` 是公共层：新增功能优先复用 `DetailScaffold` / `CoslinkPage` / `AppTextField` / `PhotoPicker` / `Theme.of(context).colorScheme`。
- 新增 Android 原生能力通过 `MainActivity.kt` 的 `coslink/native` 通道 + `NativeBridge` 暴露，不引入第三方插件依赖（当前 Flutter 侧零第三方运行时依赖，仅 `material_ui`）。

## APKSim 联调记录

已使用 APKSim 0.109.0 运行 `--dart-define=COSLINK_API_BASE=http://127.0.0.1:8000/api/v1 --dart-define=COSLINK_DEBUG_SAMPLES=true` 构建的 `app-release.apk`，连接本地 PHP API（0.6.0）逐项验证：

- 首页健康检查显示 `LIVE` / `API 已连接` 与请求 ID；冷启动后通过 Keystore 加密会话自动恢复登录（无需重新登录）。
- 邮箱登录、验证码注册（从 `runtime/mail/` 读取验证码）、退出登录均成功，退出后不再出现误报的错误提示。
- 我的：头像上传（调试示例图 → multipart）、城市/简介保存、头像回显；设置页亮/暗主题切换与持久化、退出其他设备与改密表单渲染。
- 账号 2.1（APKSim 实机）：首页显示本地 PHP API `LIVE`；进入「我的」显示账号登录（邮箱或手机号 + 密码、验证码登录、忘记密码入口），切换「注册账号」显示邮箱注册/手机号注册双通道、昵称/验证码/密码校验与禁用态。真实登录提交在本次并发联调时受本地服务副本切换影响未在 APKSim 内完成；登录、手机号注册、验证码登录、刷新轮换、设备撤销、隐私、重置密码、注销等完整接口链路由 `tests/account.php`（隔离库）与 Flutter 数据层/Widget 测试覆盖。
- 创作者中心：已通过/已驳回记录与驳回原因、我的服务、我的档期（新建 10:00–11:00 档期成功；已占用档期删除按钮禁用）、编辑服务表单完整预填、公开创作者主页与 TA 的服务。
- 服务市场 → 服务详情 → 预约：选择套餐与档期、填写电话提交（幂等键）→ 预约详情（待接单/已接受/已拒绝状态、关键时间、时间线、取消/接受/拒绝动作；拒绝必填原因弹窗与校验）。
- 消息：创作者收到新预约通知并点击「查看预约详情」；客户收到「已接单」通知；私信会话列表显示“我：…”预览，聊天页发送消息并回显。
- 社区：最新动态/我的动态；发布图文动态（调试示例图上传为 JPEG，详情与列表均正确回显图片）；点赞/取消、评论、评论计数与删除入口；社区列表返回后自动刷新。
- 未在 APKSim 手工逐项点击的部分（由单元/Widget 测试覆盖）：系统相册原生选图（APKSim 用调试示例图代替验证上传链路）、删除动态/评论、举报 409/422 弹窗、修改密码提交、退出其他设备提交、封面上传/删除、服务新建/保存。

## 已知边界与后续

1. 商品与漫展模块已接入；商品交易通过站内私信协商，不含支付或物流。
2. 聊天的「加载更早」不保留滚动锚点（与原 Android 行为一致）；轮询失败静默，手动刷新才显示错误。
3. 社区 2.5：`media` 图片/封面与视频以私有 `runtime/community/{images,videos}/` 存储（非云对象存储，多节点需共享目录）；视频 ≤20MB 且仅 MP4/MOV/WebM，本地 PHP 需调高上传限制；视频播放依赖 `video_player`，APKSim 未逐项手验播放；关注沿用 `/users/{id}/follow`。服务评价、服务收藏、找创作者等见上表。
4. 未实现 Flutter 端线上热更新；开发期可用热重载，正式发布遵循应用商店规则。
5. 无在线支付；预约、争议裁决（管理后台）与通知流程与原版本一致。
6. 本次 2.2/2.3/2.4 评价扩展（编辑创作者资料、服务范围与案例图、服务收藏、找创作者、评价展示与全部评价页）已通过 Flutter 单元/模型测试与 PHP `tests/workflow.php` 真实接口回归验证，尚未在 APKSim 逐项手工点验；APKSim 旧记录仅覆盖迁移前的页面流程。

## 仓库

组织：<https://github.com/COSLINK-PROJECT>
