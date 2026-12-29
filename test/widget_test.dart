import 'dart:convert';

import 'package:coslink_flutter/core/models/community_models.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/core/utils/format.dart';
import 'package:coslink_flutter/shared/widgets/data_image.dart';
import 'package:coslink_flutter/shared/widgets/liquid_glass_bottom_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('液态玻璃底栏展示五个栏目并支持切换', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: CoslinkTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Align(
                alignment: Alignment.bottomCenter,
                child: LiquidGlassBottomBar(
                  currentIndex: selected,
                  onChanged: (value) {
                    setState(() => selected = value);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('首页'), findsOneWidget);
    expect(find.text('社区'), findsOneWidget);
    expect(find.text('服务'), findsOneWidget);
    expect(find.text('消息'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);

    await tester.tap(find.text('社区'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(selected, 1);

    await tester.tap(find.text('我的'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(selected, 4);
  });

  test('社区动态模型兼容真实接口字段', () {
    final post = CommunityPost.fromJson({
      'id': 2,
      'body': '周末去拍了一组城市夜景',
      'image': 'data:image/jpeg;base64,aGVsbG8=',
      'author': {'id': 2, 'nickname': '小树'},
      'status': 'published',
      'liked_by_me': false,
      'like_count': 1,
      'comment_count': 1,
      'is_mine': false,
      'created_at': '2026-12-29T12:00:00Z',
      'updated_at': '2026-12-29T12:00:00Z',
    });

    expect(post.id, 2);
    expect(post.author.nickname, '小树');
    expect(post.likeCount, 1);
    expect(decodeDataImage(post.image), utf8.encode('hello'));
  });

  test('相对时间与头像首字格式化', () {
    final now = DateTime(2026, 12, 29, 12);
    expect(relativeTime(DateTime(2026, 12, 29, 11, 30), now: now), '30 分钟前');
    expect(relativeTime(DateTime(2026, 12, 29, 9), now: now), '3 小时前');
    expect(initialOf('小树'), '小');
    expect(initialOf(''), 'C');
  });
}
