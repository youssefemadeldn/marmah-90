namespace Marmah90.Data.Enums;

public enum UserRole { Player, Admin }

public enum AppLanguage { Ar, En }

public enum BookingStatus { Held, Confirmed, Cancelled, Expired }

public enum CancelledBy { Player, Admin, System }

public enum DevicePlatform { Android, Ios }

public enum AnnouncementType { Announcement, Offer, ScheduleChange }

// BookedThisWeek: players with a confirmed booking starting in the next 7 days.
public enum AnnouncementAudience { AllPlayers, BookedThisWeek }

public enum AnnouncementStatus { Scheduled, Sending, Sent, Failed, Cancelled }
