namespace Marmah90.WebAPI.Tests.Common;

/// <summary>
/// The classes that drive a whole web host share one collection, so they run one at a time.
/// Each host builds its own SQLite database and its own server; running several at once makes
/// them contend for the machine and produces failures that never happen on their own.
/// </summary>
[CollectionDefinition(Name)]
public class ApiShapeCollection
{
    public const string Name = "api-shape";
}
