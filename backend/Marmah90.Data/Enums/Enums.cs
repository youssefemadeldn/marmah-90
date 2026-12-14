namespace Marmah90.Data.Enums;

public enum UserRole { PLAYER, CLUB_ADMIN, SUPER_ADMIN }

// Stored as a string, like every other enum here. The members are upper case because the
// stored values are PENDING, ACTIVE and INACTIVE: the master design names them that way and
// the migration that seeds the launch club writes 'ACTIVE'.
public enum ClubStatus { PENDING, ACTIVE, INACTIVE }

public enum AppLanguage { Ar, En }

public enum BookingStatus { Held, Confirmed, Cancelled, Expired }

public enum CancelledBy { Player, Admin, System }

public enum DevicePlatform { Android, Ios }

public enum AnnouncementType { Announcement, Offer, ScheduleChange }

// BookedThisWeek: players with a confirmed booking starting in the next 7 days.
public enum AnnouncementAudience { AllPlayers, BookedThisWeek }

public enum AnnouncementStatus { Scheduled, Sending, Sent, Failed, Cancelled }
