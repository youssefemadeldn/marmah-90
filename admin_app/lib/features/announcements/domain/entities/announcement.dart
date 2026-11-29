import 'package:equatable/equatable.dart';

class Announcement extends Equatable {
  final String id;
  final String title;
  final String body;
  final String titleAr;
  final String bodyAr;
  final String type;
  final String audience;
  final String status;
  final DateTime scheduledFor;
  final DateTime? sentAt;
  final int recipientCount;
  final int deliveredCount;
  final int failedCount;
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.titleAr,
    required this.bodyAr,
    required this.type,
    required this.audience,
    required this.status,
    required this.scheduledFor,
    required this.sentAt,
    required this.recipientCount,
    required this.deliveredCount,
    required this.failedCount,
  });

  /// The text shown in the list: the admin's language first, then the other one.
  String displayTitle(bool arabic) => arabic ? (titleAr.isNotEmpty ? titleAr : title) : (title.isNotEmpty ? title : titleAr);
  String displayBody(bool arabic) => arabic ? (bodyAr.isNotEmpty ? bodyAr : body) : (body.isNotEmpty ? body : bodyAr);

  @override
  List<Object?> get props => [id, status, recipientCount, deliveredCount, failedCount, scheduledFor, sentAt];
}

class AnnouncementsPage extends Equatable {
  final List<Announcement> items;
  final bool hasMore;
  const AnnouncementsPage(this.items, {required this.hasMore});
  @override
  List<Object?> get props => [items, hasMore];
}

class AudiencePreview extends Equatable {
  final int recipients;
  final int devices;
  const AudiencePreview({required this.recipients, required this.devices});
  @override
  List<Object?> get props => [recipients, devices];
}

class AnnouncementDraft extends Equatable {
  final String title;
  final String body;
  final String titleAr;
  final String bodyAr;
  final String type;
  final String audience;
  final DateTime? scheduledFor;
  const AnnouncementDraft({
    required this.title,
    required this.body,
    required this.titleAr,
    required this.bodyAr,
    required this.type,
    required this.audience,
    this.scheduledFor,
  });
  @override
  List<Object?> get props => [title, body, titleAr, bodyAr, type, audience, scheduledFor];
}

/// A ready-made example the admin can tap to fill the form.
class AnnouncementTemplate {
  final String type;
  final String titleAr;
  final String bodyAr;
  final String titleEn;
  final String bodyEn;
  const AnnouncementTemplate({
    required this.type,
    required this.titleAr,
    required this.bodyAr,
    required this.titleEn,
    required this.bodyEn,
  });
}

const announcementTemplates = <AnnouncementTemplate>[
  AnnouncementTemplate(
    type: 'ScheduleChange',
    titleAr: 'الملعب مقفول الجمعة',
    bodyAr: 'الملعب مقفول يوم الجمعة للصيانة. نشوفكم السبت.',
    titleEn: 'Pitch closed on Friday',
    bodyEn: 'The pitch is closed on Friday for maintenance. See you on Saturday.',
  ),
  AnnouncementTemplate(
    type: 'Offer',
    titleAr: 'خصم 20% الويكند',
    bodyAr: 'احجز مواعيد الجمعة والسبت بخصم 20%. العرض لفترة محدودة.',
    titleEn: '20% off this weekend',
    bodyEn: 'Book Friday and Saturday slots with 20% off. Limited time.',
  ),
  AnnouncementTemplate(
    type: 'ScheduleChange',
    titleAr: 'تغيير في مواعيد الحجز',
    bodyAr: 'مواعيد الحجز اتغيرت. راجع المواعيد المتاحة قبل ما تحجز.',
    titleEn: 'Booking times have changed',
    bodyEn: 'Booking times have changed. Check the available slots before you book.',
  ),
  AnnouncementTemplate(
    type: 'Announcement',
    titleAr: 'بطولة جديدة السبت',
    bodyAr: 'بطولة جديدة يوم السبت. سجّل فريقك دلوقتي.',
    titleEn: 'New tournament on Saturday',
    bodyEn: 'A new tournament on Saturday. Register your team now.',
  ),
];
