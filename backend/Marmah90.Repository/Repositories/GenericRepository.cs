using Marmah90.Data.Contexts;
using Marmah90.Repository.Interfaces;
using Marmah90.Repository.Specifications;
using Microsoft.EntityFrameworkCore;

namespace Marmah90.Repository.Repositories;

public class GenericRepository<TEntity, TKey>(Marmah90DbContext context) : IGenericRepository<TEntity, TKey>
    where TEntity : class
{
    private readonly DbSet<TEntity> _set = context.Set<TEntity>();

    public async Task<TEntity?> GetByIdAsync(TKey id) => await _set.FindAsync(id);

    public async Task<TEntity?> GetByIdWithSpecAsync(ISpecification<TEntity> spec)
        => await SpecificationEvaluator.GetQuery(_set, spec).FirstOrDefaultAsync();

    public async Task<IReadOnlyList<TEntity>> ListAllAsync() => await _set.AsNoTracking().ToListAsync();

    public async Task<IReadOnlyList<TEntity>> ListAllWithSpecAsync(ISpecification<TEntity> spec)
        => await SpecificationEvaluator.GetQuery(_set, spec).ToListAsync();

    public async Task<TEntity> AddAsync(TEntity entity)
    {
        await _set.AddAsync(entity);
        return entity;
    }

    public async Task<List<TEntity>> AddRangeAsync(List<TEntity> entities)
    {
        await _set.AddRangeAsync(entities);
        return entities;
    }

    public void Update(TEntity entity) => _set.Update(entity);

    public void Delete(TEntity entity) => _set.Remove(entity);

    public async Task<int> CountAsync() => await _set.CountAsync();

    public async Task<int> CountWithSpecAsync(ISpecification<TEntity> spec)
        => await SpecificationEvaluator.GetCountQuery(_set, spec).CountAsync();

    public async Task<bool> ExistsAsync(TKey id) => await _set.FindAsync(id) is not null;
}
