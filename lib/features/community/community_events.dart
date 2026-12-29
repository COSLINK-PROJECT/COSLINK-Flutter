import 'package:flutter/foundation.dart';

/// 社区内容变更计数：发布 / 删除动态后递增，供常驻主壳的社区列表刷新。
///
/// 社区 Tab 位于 `IndexedStack` 中常驻；发帖页被 `pushReplacement` 为详情页后，
/// 列表无法通过 `await Navigator.push` 感知详情页的删除操作，因此用该计数器通知。
final ValueNotifier<int> communityContentRevision = ValueNotifier<int>(0);

void notifyCommunityContentChanged() {
  communityContentRevision.value++;
}
