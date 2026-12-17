using Marmah90.Data.Entities;
using Marmah90.Data.Tenancy;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;

namespace Marmah90.Data.Contexts;

public class Marmah90DbContext(DbContextOptions<Marmah90DbContext> options, IClubContext clubContext)
    : IdentityUserContext<AppUser, Guid>(options)
{
    private readonly IClubContext _clubContext = clubContext;

    // Read through properties on the instance, never through a value captured at startup: EF
    // re-evaluates these for every query, so the mode can change between the request that
    // serves a club admin and the job that processes every club.
    private Guid FilterClubId => _clubContext.ClubId;
    private bool FilterCrossTenant => _clubContext.IsCrossTenant;

    public DbSet<Club> Clubs => Set<Club>();
    public DbSet<Pitch> Pitches => Set<Pitch>();
    public DbSet<PitchSettings> PitchSettings => Set<PitchSettings>();
    public DbSet<Slot> Slots => Set<Slot>();
    public DbSet<Booking> Bookings => Set<Booking>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();
    public DbSet<PasswordResetToken> PasswordResetTokens => Set<PasswordResetToken>();
    public DbSet<DeviceToken> DeviceTokens => Set<DeviceToken>();
    public DbSet<Announcement> Announcements => Set<Announcement>();
    public DbSet<UserNotification> UserNotifications => Set<UserNotification>();
    public DbSet<VenueBookingRecord> VenueBookingRecords => Set<VenueBookingRecord>();

    public DbSet<AuditLog> AuditLogs => Set<AuditLog>();
    public DbSet<MediaAsset> MediaAssets => Set<MediaAsset>();
    public DbSet<MediaReport> MediaReports => Set<MediaReport>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(Marmah90DbContext).Assembly);

        // Isolation lives here, under every query the repository builds, so a query written
        // without a club predicate still cannot return another club's rows.
        //
        // The filter reads both fields, because one is not enough: a club admin request must
        // never see another club's rows, but a player's bookings span clubs, and a background
        // job has to process every club. Club admin requests run club-scoped; player requests
        // and jobs run cross-tenant.
        //
        // AppUser and UserNotification get no filter: players belong to no club, and an inbox
        // row is already scoped to the one user who can read it.
        modelBuilder.Entity<Slot>().HasQueryFilter(e => FilterCrossTenant || e.ClubId == FilterClubId);
        modelBuilder.Entity<Pitch>().HasQueryFilter(e => FilterCrossTenant || e.ClubId == FilterClubId);
        modelBuilder.Entity<PitchSettings>().HasQueryFilter(e => FilterCrossTenant || e.ClubId == FilterClubId);
        modelBuilder.Entity<Booking>().HasQueryFilter(e => FilterCrossTenant || e.ClubId == FilterClubId);
        modelBuilder.Entity<Announcement>().HasQueryFilter(e => FilterCrossTenant || e.ClubId == FilterClubId);
        modelBuilder.Entity<VenueBookingRecord>().HasQueryFilter(e => FilterCrossTenant || e.ClubId == FilterClubId);
        // A club's pictures are the club's rows; a person's photo has no club, the way AppUser has none.
        modelBuilder.Entity<MediaAsset>().HasQueryFilter(e => FilterCrossTenant || e.ClubId == null || e.ClubId == FilterClubId);

        modelBuilder.Entity<MediaAsset>(e =>
        {
            e.Property(x => x.Key).HasMaxLength(300);
            e.Property(x => x.ContentType).HasMaxLength(40);
            e.HasIndex(x => x.Key).IsUnique();
            e.HasIndex(x => new { x.OwnerType, x.OwnerId, x.Surface, x.Status });
        });

        // A report belongs to two people and no club, the way AppUser has no club: the filter would hide a
        // player's own reports from them the moment they looked at a different club.
        modelBuilder.Entity<MediaReport>(e =>
        {
            e.Property(x => x.Note).HasMaxLength(500);
            e.Property(x => x.Outcome).HasMaxLength(500);
            // One report per person per picture: tapping twice is the same report, not a second one.
            e.HasIndex(x => new { x.MediaAssetId, x.ReporterUserId }).IsUnique();
            e.HasIndex(x => x.ReportedUserId);
            e.HasOne(x => x.MediaAsset).WithMany().HasForeignKey(x => x.MediaAssetId).OnDelete(DeleteBehavior.Cascade);
        });
    }

    public override Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
    {
        foreach (var entry in ChangeTracker.Entries<Booking>().Where(e => e.State == EntityState.Modified))
            entry.Entity.RowVersion = Guid.NewGuid();

        RecordVenueHistory();
        return base.SaveChangesAsync(cancellationToken);
    }

    /// <summary>
    /// Keeps <see cref="VenueBookingRecords"/> in step with the bookings, inside
    /// the same save as the booking change itself.
    ///
    /// It lives here rather than in each service on purpose: a hold, a
    /// confirmation, a player cancel, an admin cancel, a walk-in booking and the
    /// expiry job all end in this one method, so no path that changes a booking
    /// can miss the record. Nothing about the person is copied, because there is
    /// nowhere on the record to put it.
    /// </summary>
    private void RecordVenueHistory()
    {
        var touched = ChangeTracker.Entries<Booking>()
            .Where(e => e.State is EntityState.Added or EntityState.Modified)
            .Select(e => e.Entity)
            .ToList();
        if (touched.Count == 0) return;

        var ids = touched.Select(b => b.Id).ToList();
        var existing = VenueBookingRecords
            .Where(r => ids.Contains(r.BookingId))
            .ToDictionary(r => r.BookingId);

        var now = DateTime.UtcNow;
        foreach (var booking in touched)
        {
            var slot = booking.Slot ?? Slots.Find(booking.SlotId);
            if (slot is null) continue;

            if (!existing.TryGetValue(booking.Id, out var record))
            {
                record = new VenueBookingRecord
                {
                    Id = Guid.NewGuid(),
                    BookingId = booking.Id,
                    RecordedAt = now,
                };
                VenueBookingRecords.Add(record);
                existing[booking.Id] = record;
            }

            record.ClubId = slot.ClubId;
            record.SlotId = booking.SlotId;
            record.BusinessDate = slot.BusinessDate;
            record.StartsAt = slot.StartsAt;
            record.EndsAt = slot.EndsAt;
            record.Price = booking.PriceAtBooking;
            record.Status = booking.Status;
            record.CreatedByAdmin = booking.CreatedByAdmin;
            record.UpdatedAt = now;
        }
    }
}
