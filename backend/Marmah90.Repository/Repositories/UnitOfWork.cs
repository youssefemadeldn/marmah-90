using System.Collections.Concurrent;
using Marmah90.Data.Contexts;
using Marmah90.Data.Entities;
using Marmah90.Repository.Interfaces;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Marmah90.Repository.Repositories;

public class UnitOfWork(Marmah90DbContext context) : IUnitOfWork, IDisposable
{
    private readonly ConcurrentDictionary<Type, object> _repositories = new();

    public IGenericRepository<TEntity, TKey> Repository<TEntity, TKey>() where TEntity : class
        => (IGenericRepository<TEntity, TKey>)_repositories.GetOrAdd(
            typeof(TEntity), _ => new GenericRepository<TEntity, TKey>(context));

    public async Task<int> SaveChangesAsync()
    {
        try
        {
            return await context.SaveChangesAsync();
        }
        catch (DbUpdateException ex) when (IsUniqueViolation(ex))
        {
            throw new UniqueConstraintViolationException(ex);
        }
    }

    public async Task<IUnitOfWorkTransaction> BeginTransactionAsync()
        => new Transaction(await context.Database.BeginTransactionAsync());

    public async Task<PitchSettings> GetPitchSettingsAsync(Guid clubId)
        => await context.PitchSettings.FirstOrDefaultAsync(x => x.ClubId == clubId)
           ?? throw new ClubSettingsNotFoundException(clubId);

    public async Task<Pitch?> GetPitchAsync(Guid clubId)
        => await context.Pitches
            .Where(x => x.ClubId == clubId && x.IsActive)
            .OrderBy(x => x.CreatedAt)
            .FirstOrDefaultAsync();

    public ValueTask DisposeAsync() => context.DisposeAsync();
    public void Dispose() => context.Dispose();

    private static bool IsUniqueViolation(DbUpdateException ex)
        => ex.InnerException is { } inner
           && (inner.GetType().Name == "PostgresException" && inner.Message.Contains("23505")
               || inner.Message.Contains("UNIQUE constraint failed", StringComparison.OrdinalIgnoreCase));

    private sealed class Transaction(IDbContextTransaction inner) : IUnitOfWorkTransaction
    {
        public Task CommitAsync() => inner.CommitAsync();
        public Task RollbackAsync() => inner.RollbackAsync();
        public ValueTask DisposeAsync() => inner.DisposeAsync();
    }
}
