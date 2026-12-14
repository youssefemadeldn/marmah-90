using Marmah90.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Marmah90.Data.Configurations;

public class AppUserConfiguration : IEntityTypeConfiguration<AppUser>
{
    public void Configure(EntityTypeBuilder<AppUser> builder)
    {
        builder.Property(x => x.FullName).HasMaxLength(100).IsRequired();
        builder.Property(x => x.PhoneNumber).HasMaxLength(20);
        builder.Property(x => x.Role).HasConversion<string>().HasMaxLength(20);
        builder.Property(x => x.PreferredLanguage).HasConversion<string>().HasMaxLength(5);
        builder.HasIndex(x => x.Role);
        builder.HasIndex(x => x.ClubId);

        // The role and club check constraint is phase C: the roles are still Admin and Player
        // until the rename, so an Admin row with a club would violate a rule naming CLUB_ADMIN.
        builder.HasOne<Club>().WithMany()
            .HasForeignKey(x => x.ClubId).OnDelete(DeleteBehavior.Restrict);
    }
}

public class ClubConfiguration : IEntityTypeConfiguration<Club>
{
    public void Configure(EntityTypeBuilder<Club> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Name).HasMaxLength(100).IsRequired();
        builder.Property(x => x.NameAr).HasMaxLength(100);
        builder.Property(x => x.LogoUrl).HasMaxLength(500);
        builder.Property(x => x.Description).HasMaxLength(1000);
        builder.Property(x => x.AddressLine).HasMaxLength(200);
        builder.Property(x => x.City).HasMaxLength(100);
        builder.Property(x => x.ContactPhone).HasMaxLength(20);
        builder.Property(x => x.ContactName).HasMaxLength(100);
        builder.Property(x => x.ContactEmail).HasMaxLength(200);
        builder.Property(x => x.Note).HasMaxLength(1000);
        builder.Property(x => x.Status).HasConversion<string>().HasMaxLength(20).IsRequired();
        builder.Property(x => x.CommissionRate).HasPrecision(5, 4);
        builder.Property(x => x.SettingsJson).HasColumnType("jsonb");

        // The marketplace list and the approval queue.
        builder.HasIndex(x => x.Status);
    }
}

public class PitchConfiguration : IEntityTypeConfiguration<Pitch>
{
    public void Configure(EntityTypeBuilder<Pitch> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Name).HasMaxLength(100).IsRequired();
        builder.Property(x => x.NameAr).HasMaxLength(100);

        builder.HasOne(x => x.Club).WithMany()
            .HasForeignKey(x => x.ClubId).OnDelete(DeleteBehavior.Restrict);
        builder.HasIndex(x => x.ClubId);
    }
}

public class PitchSettingsConfiguration : IEntityTypeConfiguration<PitchSettings>
{
    public void Configure(EntityTypeBuilder<PitchSettings> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Name).HasMaxLength(100).IsRequired();
        builder.Property(x => x.NameAr).HasMaxLength(100);
        builder.Property(x => x.TimeZoneId).HasMaxLength(64).IsRequired();
        builder.Property(x => x.ContactPhone).HasMaxLength(20).IsRequired();
        builder.Property(x => x.DefaultPrice).HasPrecision(10, 2);

        // One settings row per club. Nullable in the model until M3 makes it required.
        builder.HasOne<Club>().WithMany()
            .HasForeignKey(x => x.ClubId).OnDelete(DeleteBehavior.Cascade);
        builder.HasIndex(x => x.ClubId).IsUnique();
    }
}

public class SlotConfiguration : IEntityTypeConfiguration<Slot>
{
    public void Configure(EntityTypeBuilder<Slot> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Price).HasPrecision(10, 2);

        // Nullable in the model until M3 makes them required: M1 has to add them fillable,
        // because M2 fills them before anything can enforce them.

        builder.HasOne<Club>().WithMany()
            .HasForeignKey(x => x.ClubId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(x => x.Pitch).WithMany()
            .HasForeignKey(x => x.PitchId).OnDelete(DeleteBehavior.Restrict);

        // Uniqueness belongs to the pitch, not the club: a club with two pitches needs two slots
        // at 7 PM. The old global unique index on StartsAt was dropped in M3.
        builder.HasIndex(x => new { x.PitchId, x.StartsAt }).IsUnique();

        // Club-wide schedule and availability, and the per-pitch day view. The plain
        // BusinessDate index stays: this migration adds, it does not tidy.
        builder.HasIndex(x => x.BusinessDate);
        builder.HasIndex(x => new { x.ClubId, x.BusinessDate });
        builder.HasIndex(x => new { x.PitchId, x.BusinessDate });

        // The unique alternate key on (Id, ClubId) is declared by the booking relationship below
        // (HasPrincipalKey), because that is what needs it. It arrived in M3 with the enforcement:
        // an alternate key makes its columns required, and Slots.ClubId stayed nullable until then.
    }
}

public class BookingConfiguration : IEntityTypeConfiguration<Booking>
{
    public void Configure(EntityTypeBuilder<Booking> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Status).HasConversion<string>().HasMaxLength(20);
        builder.Property(x => x.CancelledBy).HasConversion<string>().HasMaxLength(20);
        builder.Property(x => x.PriceAtBooking).HasPrecision(10, 2);

        // The composite foreign key to Slots(Id, ClubId), added in M3 after M2 set both sides from
        // the same source. It makes a booking whose club disagrees with its slot impossible at the
        // database level, and creating it validated the rows M2 had just written.
        builder.HasOne(x => x.Slot).WithMany(x => x.Bookings)
            .HasForeignKey(x => new { x.SlotId, x.ClubId })
            .HasPrincipalKey(s => new { s.Id, s.ClubId })
            .OnDelete(DeleteBehavior.Restrict);
        builder.HasOne(x => x.Club).WithMany()
            .HasForeignKey(x => x.ClubId).OnDelete(DeleteBehavior.Restrict);
        builder.HasIndex(x => new { x.ClubId, x.Status });
        builder.HasOne(x => x.User).WithMany(x => x.Bookings)
            .HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.SetNull);

        // The database itself refuses a second active booking on one slot.
        builder.HasIndex(x => x.SlotId).IsUnique()
            .HasFilter("\"Status\" IN ('Held', 'Confirmed')")
            .HasDatabaseName("UX_Bookings_ActivePerSlot");
        builder.HasIndex(x => new { x.UserId, x.Status });
        builder.HasIndex(x => x.CustomerPhone);
    }
}

public class VenueBookingRecordConfiguration : IEntityTypeConfiguration<VenueBookingRecord>
{
    public void Configure(EntityTypeBuilder<VenueBookingRecord> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Status).HasConversion<string>().HasMaxLength(20);
        builder.Property(x => x.Price).HasPrecision(10, 2);

        // One record per booking, enforced by the database: a booking change can
        // never leave two rows behind and be counted twice.
        builder.HasIndex(x => x.BookingId).IsUnique();
        builder.HasIndex(x => x.BusinessDate);

        builder.HasOne<Club>().WithMany()
            .HasForeignKey(x => x.ClubId).OnDelete(DeleteBehavior.Restrict);

        // No relationship is configured here on purpose. This table has no
        // foreign key, so deleting a user or a booking cascades nowhere near it.
    }
}

public class RefreshTokenConfiguration : IEntityTypeConfiguration<RefreshToken>
{
    public void Configure(EntityTypeBuilder<RefreshToken> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.TokenHash).HasMaxLength(128).IsRequired();
        builder.HasIndex(x => x.TokenHash).IsUnique();
        builder.HasOne(x => x.User).WithMany(x => x.RefreshTokens)
            .HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class PasswordResetTokenConfiguration : IEntityTypeConfiguration<PasswordResetToken>
{
    public void Configure(EntityTypeBuilder<PasswordResetToken> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.TokenHash).HasMaxLength(128).IsRequired();
        builder.HasIndex(x => x.TokenHash).IsUnique();
        builder.HasOne(x => x.User).WithMany()
            .HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class DeviceTokenConfiguration : IEntityTypeConfiguration<DeviceToken>
{
    public void Configure(EntityTypeBuilder<DeviceToken> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Platform).HasConversion<string>().HasMaxLength(10);
        builder.HasIndex(x => x.FcmToken).IsUnique();
        builder.HasOne(x => x.User).WithMany(x => x.DeviceTokens)
            .HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class AnnouncementConfiguration : IEntityTypeConfiguration<Announcement>
{
    public void Configure(EntityTypeBuilder<Announcement> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Type).HasConversion<string>().HasMaxLength(20);
        builder.Property(x => x.Audience).HasConversion<string>().HasMaxLength(20);
        builder.Property(x => x.Status).HasConversion<string>().HasMaxLength(12);
        builder.HasIndex(x => new { x.Status, x.ScheduledFor });
        builder.HasIndex(x => new { x.CreatedByUserId, x.CreatedAt });

        builder.HasIndex(x => new { x.ClubId, x.Status, x.ScheduledFor });
    }
}

public class UserNotificationConfiguration : IEntityTypeConfiguration<UserNotification>
{
    public void Configure(EntityTypeBuilder<UserNotification> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Type).HasConversion<string>().HasMaxLength(20);
        builder.HasIndex(x => new { x.UserId, x.CreatedAt });
        builder.HasOne<AppUser>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
    }
}

public class AuditLogConfiguration : IEntityTypeConfiguration<AuditLog>
{
    public void Configure(EntityTypeBuilder<AuditLog> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Action).HasMaxLength(100).IsRequired();
        builder.Property(x => x.Payload).HasColumnType("jsonb").IsRequired();
        builder.HasIndex(x => new { x.ClubId, x.CreatedAt });
    }
}
