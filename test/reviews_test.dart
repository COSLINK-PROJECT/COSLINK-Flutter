import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/models/service_models.dart';
import 'package:coslink_flutter/features/bookings/booking_models.dart';
import 'package:coslink_flutter/features/reviews/review_repository.dart';
import 'package:coslink_flutter/features/reviews/review_widgets.dart';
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
}
