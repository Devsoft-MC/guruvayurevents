using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace GuruvayurEvents.Infrastructure.Persistence;

public sealed class FoundationDesignTimeFactory : IDesignTimeDbContextFactory<FoundationDbContext>
{
    public FoundationDbContext CreateDbContext(string[] args)
    {
        // Model inspection and script generation require no deployment credentials.
        var options = new DbContextOptionsBuilder<FoundationDbContext>().UseNpgsql().Options;
        return new FoundationDbContext(options);
    }
}
