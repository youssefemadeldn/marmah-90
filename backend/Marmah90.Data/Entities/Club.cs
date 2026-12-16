using System.ComponentModel.DataAnnotations;
using Marmah90.Data.Enums;

namespace Marmah90.Data.Entities;

/// <summary>
/// A club is the tenant: an independent sports club or venue that owns its pitches, slots,
/// prices, bookings, staff and announcements. Kafr El Regalt Club is the first one.
///
/// Nothing may assume a Club is the root of the object graph. Code references a club by its
/// id only, never as "the only club", so a group owner above Club stays an additive change.
/// </summary>
public class Club
{
    public Guid Id { get; set; }

    public string Name { get; set; } = string.Empty;

    public string? NameAr { get; set; }

    /// <summary>Absolute URL. Null renders the Marmah 90 mark as fallback.</summary>
    public string? LogoUrl { get; set; }

    /// <summary>The club's cover picture, the wide one behind the header. Same shape and same limit as
    /// LogoUrl: the public URL as it was written when the picture was committed, resolved at read by
    /// MediaUrlResolver.</summary>
    [MaxLength(500)]
    public string? CoverUrl { get; set; }

    public string? Description { get; set; }

    public string? AddressLine { get; set; }

    public string? City { get; set; }

    // Nullable on purpose: a club can exist before its coordinates are entered.
    public double? Latitude { get; set; }
    public double? Longitude { get; set; }

    /// <summary>Replaces the venue phone that used to be compiled into the settings row.</summary>
    public string? ContactPhone { get; set; }

    /// <summary>Who applied through Register Your Club. Null on a club a super admin created.</summary>
    public string? ContactName { get; set; }

    /// <summary>The applicant's address, for the approval queue and the reply.</summary>
    public string? ContactEmail { get; set; }

    /// <summary>Free text from the applicant, and the reason recorded on a rejection.</summary>
    public string? Note { get; set; }

    /// <summary>Platform-owned. A club admin can never change it.</summary>
    public ClubStatus Status { get; set; } = ClubStatus.PENDING;

    /// <summary>Nullable by decision: no code reads it in phases A to D and nothing charges it.</summary>
    public decimal? CommissionRate { get; set; }

    /// <summary>Extension point for per-club metadata without a migration each time.</summary>
    public string? SettingsJson { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
