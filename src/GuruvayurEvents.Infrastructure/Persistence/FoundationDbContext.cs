using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Conventions;

namespace GuruvayurEvents.Infrastructure.Persistence;

public sealed partial class FoundationDbContext(DbContextOptions<FoundationDbContext> options)
    : DbContext(options)
{
    protected override void ConfigureConventions(ModelConfigurationBuilder configurationBuilder)
    {
        // Only map indexes that exist in the reviewed PostgreSQL schema.
        configurationBuilder.Conventions.Remove<ForeignKeyIndexConvention>();
    }
}
