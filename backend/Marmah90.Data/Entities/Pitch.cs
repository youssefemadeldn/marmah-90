namespace Marmah90.Data.Entities;

/// <summary>
/// A bookable unit of a club. Kafr El Regalt has one today; the entity exists in phase B
/// because adding it later would change the slot API and both shipped clients, while adding
/// it now costs one table in a schema that is already changing.
/// </summary>
public class Pitch
{
    public Guid Id { get; set; }
    public Guid ClubId { get; set; }

    public string Name { get; set; } = string.Empty;
    public string? NameAr { get; set; }

    public bool IsActive { get; set; } = true;

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public Club Club { get; set; } = null!;
}
