using Marmah90.Data.Entities;

namespace Marmah90.Repository.Interfaces;

public interface IUnitOfWork : IAsyncDisposable
{
    IGenericRepository<TEntity, TKey> Repository<TEntity, TKey>() where TEntity : class;
    Task<int> SaveChangesAsync();
    Task<IUnitOfWorkTransaction> BeginTransactionAsync();

    /// <summary>
    /// The settings row of one club. There is no parameterless form on purpose: leaving one in
    /// place is how a per-club settings table quietly behaves like a global one.
    /// </summary>
    Task<PitchSettings> GetPitchSettingsAsync(Guid clubId);

    /// <summary>The club's active pitch, or null when it has none.</summary>
    Task<Pitch?> GetPitchAsync(Guid clubId);
}

public interface IUnitOfWorkTransaction : IAsyncDisposable
{
    Task CommitAsync();
    Task RollbackAsync();
}
