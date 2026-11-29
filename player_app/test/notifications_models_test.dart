import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/features/notifications/domain/notification_models.dart';

void main() {
  test('InboxItem parses the API shape and can be marked read', () {
    final item = InboxItem.fromJson({
      'id': 'a1',
      'type': 'Offer',
      'title': 'خصم',
      'body': 'خصم 20%',
      'createdAt': '2026-11-29T10:00:00Z',
      'isRead': false,
    });
    expect(item.isRead, isFalse);
    expect(item.asRead().isRead, isTrue);
    expect(item.asRead().id, 'a1');
  });

  test('NotificationSettings round-trips and copies one toggle', () {
    final s = NotificationSettings.fromJson({'announcements': true, 'offers': true, 'scheduleChanges': true});
    final off = s.copyWith(offers: false);
    expect(off.toJson(), {'announcements': true, 'offers': false, 'scheduleChanges': true});
    expect(s.offers, isTrue);
  });
}
