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
    }
}

public class SlotConfiguration : IEntityTypeConfiguration<Slot>
{
    public void Configure(EntityTypeBuilder<Slot> builder)
    {
        builder.HasKey(x => x.Id);
        builder.Property(x => x.Price).HasPrecision(10, 2);
        builder.HasIndex(x => x.StartsAt).IsUnique();
        builder.HasIndex(x => x.BusinessDate);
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

        builder.HasOne(x => x.Slot).WithMany(x => x.Bookings)
            .HasForeignKey(x => x.SlotId).OnDelete(DeleteBehavior.Restrict);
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
