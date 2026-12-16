import '../../domain/entities/club_card.dart';

class ClubCardResponse {
  const ClubCardResponse._();

  static ClubCard fromJson(Map<String, dynamic> json) => ClubCard(
        id: json['id'] as String,
        name: json['name'] as String,
        nameAr: json['nameAr'] as String?,
        logoUrl: json['logoUrl'] as String?,
        coverUrl: json['coverUrl'] as String?,
        description: json['description'] as String?,
        city: json['city'] as String?,
      );
}
