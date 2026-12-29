import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/models/service_models.dart';
import 'package:coslink_flutter/features/bookings/booking_models.dart';
import 'package:coslink_flutter/features/reviews/review_repository.dart';
import 'package:coslink_flutter/features/reviews/review_models.dart';
import 'package:coslink_flutter/features/reviews/review_widgets.dart';
import 'package:coslink_flutter/features/notifications/notification_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

void main() {
  test('仅已完成且未评价的客户可提交', () {
    final data = {
      'status': 'COMPLETED',
      'customer': {'id': 2},
      'can_review': true,
    };
    final b = BookingDetail.fromJson(data);
    expect(b.reviewableByCustomer(2), isTrue);
    expect(b.reviewableByCustomer(1), isFalse);
    for (final status in bookingStatuses.keys.where((s) => s != 'COMPLETED')) {
      expect(
        BookingDetail.fromJson({...data, 'status': status})
            .reviewableByCustomer(2),
        isFalse,
      );
    }
    expect(
      BookingDetail.fromJson({
        ...data,
        'review': {'status': 'hidden'},
      }).reviewableByCustomer(2),
      isFalse,
    );
  });
  test('提交幂等头与已隐藏评价', () async {
    final fake = FakeTransport((r) {
      switch (r.path) {
        case 'auth/login':
          return envelope({
            'user': {'id': 2},
            'access_token': 'access',
            'refresh_token': 'refresh',
          });
        case 'bookings/7/reviews':
          expect(r.method, 'POST');
          expect(r.bearer, 'access');
          expect(r.headers['Idempotency-Key'], 'key');
          expect(r.body, {'rating': 4, 'content': '很棒'});
          return envelope({'review': r.body, 'can_review': false});
        case 'creators/me/reviews':
          expect(r.bearer, 'access');
          return envelope({
            'total': 1,
            'count': 0,
            'items': [
              {'status': 'hidden', 'hidden_reason': '违规'},
            ],
          });
        default:
          fail(r.path);
      }
    });
    final auth = AuthRepository(transport: fake);
    final repo = ReviewRepository(auth);
    await auth.login('a@example.test', 'test123456');
    final updated = await repo.submit(
      7,
      rating: 4,
      content: ' 很棒 ',
      idempotencyKey: 'key',
    );
    expect(updated.review?.rating, 4);
    final inbox = await repo.receivedReviews();
    expect(inbox.items.single.hidden, isTrue);
    expect(inbox.count, 0);
    expect(
      ServiceCardItem.fromJson({'rating_average': 4.3}).ratingAverage,
      4.3,
    );
    expect(ServiceDetail.fromJson({}).ratingAverage, isNull);
  });
  testWidgets('可点击选择星级', (t) async {
    var value = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, set) => RatingInput(
              value: value,
              onChanged: (v) => set(() => value = v),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const ValueKey('rating-star-4')));
    await t.pump();
    expect(value, 4);
    expect(find.text('满意（4 星）'), findsOneWidget);
  });

  test('评分分页、收到评价与通知类型解析', () {
    final page = ServiceReviewPage.fromJson({
      'total': 21,
      'average': 4.3,
      'count': 21,
      'distribution': {'5': 10, '4': 11},
      'items': [
        {
          'id': 1,
          'rating': 5,
          'content': '很好',
          'package_name': '基础',
          'author': {'id': 2, 'nickname': '小树'},
          'is_mine': true,
          'created_at': '2026-12-30T00:00:00Z',
        },
      ],
    });
    expect(page.hasMore, isTrue);
    expect(page.remaining, 20);
    expect(page.countFor(5), 10);
    expect(page.countFor(1), 0);
    expect(page.items.single.isMine, isTrue);
    expect(page.items.single.authorNickname, '小树');

    final merged = page.appended(
      ServiceReviewPage.fromJson({
        'total': 21,
        'average': 4.3,
        'count': 21,
        'distribution': {'5': 10, '4': 11},
        'items': [],
      }),
    );
    expect(merged.items.length, 1);

    final empty = ServiceReviewPage.fromJson({
      'total': 0,
      'count': 0,
      'average': null,
      'distribution': {},
      'items': [],
    });
    expect(empty.average, isNull);
    expect(empty.items, isEmpty);

    final received = ReceivedReviewPage.fromJson({
      'total': 2,
      'average': 4.0,
      'count': 1,
      'items': [
        {
          'id': 3,
          'rating': 4,
          'content': '不错',
          'status': 'published',
          'service_id': 9,
          'service_title': '夜景',
          'package_name': '标准',
          'author': {'id': 2, 'nickname': '路人甲'},
          'created_at': '2026-12-30T00:00:00Z',
          'updated_at': '2026-12-30T00:00:00Z',
        },
        {
          'id': 4,
          'rating': 1,
          'content': '被隐藏',
          'status': 'hidden',
          'hidden_reason': '违规',
          'service_id': 9,
          'service_title': '夜景',
          'package_name': '标准',
          'author': {'id': 3, 'nickname': '第二顾客'},
          'created_at': '2026-12-30T00:00:00Z',
          'updated_at': '2026-12-30T00:00:00Z',
        },
      ],
    });
    expect(received.average, 4.0);
    expect(received.total, 2);
    expect(received.count, 1);
    expect(received.items.first.hidden, isFalse);
    expect(received.items.last.hidden, isTrue);
    expect(received.items.last.hiddenReason, '违规');
    expect(received.hasMore, isFalse);

    final detail = BookingDetail.fromJson({
      'status': 'COMPLETED',
      'customer': {'id': 2},
      'can_review': false,
      'review': {
        'id': 7,
        'rating': 5,
        'content': '很用心',
        'status': 'hidden',
        'hidden_reason': '含联系方式',
        'created_at': '2026-12-30T00:00:00Z',
        'updated_at': '2026-12-30T00:00:00Z',
      },
    });
    expect(detail.review, isNotNull);
    expect(detail.review!.hidden, isTrue);
    expect(detail.review!.hiddenReason, '含联系方式');
    expect(detail.reviewableByCustomer(2), isFalse);
    expect(ratingLabel(null), '暂无评分');
    expect(ratingLabel(4.3), '4.3');
    expect(reviewStatusLabel('hidden'), '已被隐藏');
    expect(notificationKindLabel('booking_reviewed'), '收到评价');
    expect(notificationKindLabel('review_moderation'), '评价处理');
    expect(bookingActionLabel('review'), '评价服务');
  });
}
