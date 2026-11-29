namespace Marmah90.Repository.Repositories;

public class UniqueConstraintViolationException(Exception inner)
    : Exception("A unique constraint was violated.", inner);
