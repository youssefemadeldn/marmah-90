/// The club a club admin answers for, as the login payload describes it. Phase C makes the club
/// the single venue identity: the header, the settings screen and the live topic all read it.
class ClubSummary {
  final String id;
  final String name;
  final String? nameAr;
  final String? logoUrl;
  final String status;

  const ClubSummary({required this.id, required this.name, this.nameAr, this.logoUrl, required this.status});

  factory ClubSummary.fromJson(Map<String, dynamic> json) => ClubSummary(
        id: json['id'] as String,
        name: json['name'] as String,
        nameAr: json['nameAr'] as String?,
        logoUrl: json['logoUrl'] as String?,
        status: json['status'] as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'nameAr': nameAr, 'logoUrl': logoUrl, 'status': status};

  /// The label to show: the Arabic name when the app is in Arabic and the club has one.
  String displayName(bool arabic) => arabic && (nameAr?.trim().isNotEmpty ?? false) ? nameAr!.trim() : name;
}
