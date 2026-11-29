import '../../domain/entities/announcement.dart';

class AnnouncementResponse {
  final Map<String, dynamic> json;
  const AnnouncementResponse(this.json);

  factory AnnouncementResponse.fromJson(Map<String, dynamic> json) => AnnouncementResponse(json);

  Announcement toEntity() => Announcement(
        id: json['id'] as String,
        title: (json['title'] as String?) ?? '',
        body: (json['body'] as String?) ?? '',
        titleAr: (json['titleAr'] as String?) ?? '',
        bodyAr: (json['bodyAr'] as String?) ?? '',
        type: json['type'] as String,
        audience: json['audience'] as String,
        status: json['status'] as String,
        scheduledFor: DateTime.parse(json['scheduledFor'] as String).toUtc(),
        sentAt: json['sentAt'] == null ? null : DateTime.parse(json['sentAt'] as String).toUtc(),
        recipientCount: json['recipientCount'] as int? ?? 0,
        deliveredCount: json['deliveredCount'] as int? ?? 0,
        failedCount: json['failedCount'] as int? ?? 0,
      );
}
