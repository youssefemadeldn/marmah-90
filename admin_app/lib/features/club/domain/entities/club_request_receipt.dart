/// What the backend answers when a club application is accepted: the row it created and the
/// number of business days the applicant should wait.
class ClubRequestReceipt {
  final String clubId;
  final int responseDays;

  const ClubRequestReceipt({required this.clubId, required this.responseDays});

  factory ClubRequestReceipt.fromJson(Map<String, dynamic> json) => ClubRequestReceipt(
        clubId: json['clubId'] as String,
        responseDays: json['responseDays'] as int,
      );
}
