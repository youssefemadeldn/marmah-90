import 'package:equatable/equatable.dart';

/// A club as the marketplace lists it. Phase C made the club the venue identity, so this is what
/// the player picks before seeing a board.
class ClubCard extends Equatable {
  final String id;
  final String name;
  final String? nameAr;
  final String? logoUrl;

  /// The club's cover, the wide picture behind its name. Null for a club that has none, which is every
  /// club until an admin uploads one.
  final String? coverUrl;
  final String? description;
  final String? city;

  const ClubCard({required this.id, required this.name, this.nameAr, this.logoUrl, this.coverUrl, this.description, this.city});

  /// The label to show: the Arabic name when the app is in Arabic and the club has one.
  String displayName(bool arabic) => arabic && (nameAr?.trim().isNotEmpty ?? false) ? nameAr!.trim() : name;

  @override
  List<Object?> get props => [id, name, nameAr, logoUrl, coverUrl, description, city];
}
