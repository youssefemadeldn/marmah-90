import 'package:equatable/equatable.dart';

class InboxItem extends Equatable {
  final String id;
  final String type;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;
  const InboxItem({required this.id, required this.type, required this.title, required this.body, required this.createdAt, required this.isRead});

  factory InboxItem.fromJson(Map<String, dynamic> j) => InboxItem(
        id: j['id'] as String,
        type: j['type'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        isRead: j['isRead'] as bool,
      );

  InboxItem asRead() => InboxItem(id: id, type: type, title: title, body: body, createdAt: createdAt, isRead: true);

  @override
  List<Object?> get props => [id, isRead];
}

class NotificationSettings extends Equatable {
  final bool announcements;
  final bool offers;
  final bool scheduleChanges;
  const NotificationSettings({required this.announcements, required this.offers, required this.scheduleChanges});

  factory NotificationSettings.fromJson(Map<String, dynamic> j) => NotificationSettings(
        announcements: j['announcements'] as bool,
        offers: j['offers'] as bool,
        scheduleChanges: j['scheduleChanges'] as bool,
      );

  Map<String, dynamic> toJson() => {'announcements': announcements, 'offers': offers, 'scheduleChanges': scheduleChanges};

  NotificationSettings copyWith({bool? announcements, bool? offers, bool? scheduleChanges}) => NotificationSettings(
        announcements: announcements ?? this.announcements,
        offers: offers ?? this.offers,
        scheduleChanges: scheduleChanges ?? this.scheduleChanges,
      );

  @override
  List<Object?> get props => [announcements, offers, scheduleChanges];
}
