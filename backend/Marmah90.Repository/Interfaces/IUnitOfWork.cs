using Marmah90.Data.Entities;

namespace Marmah90.Repository.Interfaces;

public interface IUnitOfWork : IAsyncDisposable
{
    IGenericRepository<TEntity, TKey> Repository<TEntity, TKey>() where TEntity : class;
    Task<int> SaveChangesAsync();
    Task<IUnitOfWorkTransaction> BeginTransactionAsync();
    Task<PitchSettings> GetPitchSettingsAsync();
}

public interface IUnitOfWorkTransaction : IAsyncDisposable
{
    Task CommitAsync();
    Task RollbackAsync();
}
