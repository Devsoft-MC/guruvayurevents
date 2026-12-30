using GuruvayurEvents.Infrastructure.Persistence;
using GuruvayurEvents.Infrastructure.Persistence.Migrations;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Metadata;
using Xunit;

namespace GuruvayurEvents.ArchitectureTests;

public sealed class PersistenceTests
{
    [Fact]
    public void BaselineDoesNotModifyExistingObjects()
    {
        var migration = new ExistingSchemaBaseline();
        Assert.Empty(migration.UpOperations);
        Assert.Empty(migration.DownOperations);
        using var context = new FoundationDesignTimeFactory().CreateDbContext([]);
        Assert.False(context.Database.HasPendingModelChanges());
    }

    [Fact]
    public void ModelCoversReviewedSchema()
    {
        using var context = new FoundationDesignTimeFactory().CreateDbContext([]);
        var tables = context.GetService<IDesignTimeModel>().Model.GetRelationalModel().Tables.ToList();
        Assert.Equal(120, tables.Count);
        Assert.Equal(947, tables.Sum(t => t.Columns.Count()));
        Assert.Equal(172, tables.Sum(t => t.ForeignKeyConstraints.Count()));
        Assert.Equal(34, tables.Sum(t => t.CheckConstraints.Count()));
        Assert.All(tables, table =>
        {
            Assert.Equal("public", table.Schema);
            Assert.Equal("bigint", Assert.Single(table.PrimaryKey!.Columns).StoreType);
        });
    }

    private sealed class PostgreSqlFactAttribute : FactAttribute
    {
        public PostgreSqlFactAttribute()
        {
            if (string.IsNullOrEmpty(Environment.GetEnvironmentVariable("GE_TEST_SOCKET")))
            {
                Skip = "Run tests/database/verify-ef.sh with a local PostgreSQL installation.";
            }
        }
    }

    [PostgreSqlFact]
    [Trait("Category", "PostgreSQL")]
    public async Task RestoredSchemaMatchesModel()
    {
        var socket = Environment.GetEnvironmentVariable("GE_TEST_SOCKET");
        var connection = new Npgsql.NpgsqlConnectionStringBuilder
        {
            Host = socket, Database = "postgres", Username = Environment.UserName,
            Options = "-c default_transaction_read_only=on"
        };
        var options = new DbContextOptionsBuilder<FoundationDbContext>()
            .UseNpgsql(connection.ConnectionString).Options;
        await using var context = new FoundationDbContext(options);
        var model = context.GetService<IDesignTimeModel>().Model.GetRelationalModel();
        var columns = await context.Database.SqlQueryRaw<string>("""
            SELECT c.relname || '.' || a.attname || ':' || format_type(a.atttypid,a.atttypmod)
                   || ':' || a.attnotnull::text || ':' || a.attidentity::text AS "Value"
            FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid
            WHERE c.relnamespace='public'::regnamespace AND c.relkind='r'
              AND a.attnum>0 AND NOT a.attisdropped AND c.relname <> '__EFMigrationsHistory'
            """).ToListAsync();
        var expected = model.Tables.SelectMany(t => t.Columns.Select(c =>
        {
            var identity = c.PropertyMappings[0].Property.GetValueGenerationStrategy() switch
            {
                Npgsql.EntityFrameworkCore.PostgreSQL.Metadata.NpgsqlValueGenerationStrategy.IdentityAlwaysColumn => "a",
                Npgsql.EntityFrameworkCore.PostgreSQL.Metadata.NpgsqlValueGenerationStrategy.IdentityByDefaultColumn => "d",
                _ => ""
            };
            var type = c.StoreType.Replace("varchar", "character varying", StringComparison.Ordinal);
            return $"{t.Name}.{c.Name}:{type}:{(!c.IsNullable).ToString().ToLowerInvariant()}:{identity}";
        }));
        Assert.Equal(expected.Order(StringComparer.Ordinal), columns.Order(StringComparer.Ordinal));

        var relationships = await context.Database.SqlQueryRaw<string>("""
            SELECT k.conname || ':' || src.relname || '(' || string_agg(a.attname, ',' ORDER BY u.n)
                   || ')->' || dst.relname || '(' || string_agg(b.attname, ',' ORDER BY u.n) || ')' AS "Value"
            FROM pg_constraint k
            JOIN pg_class src ON src.oid=k.conrelid
            JOIN pg_class dst ON dst.oid=k.confrelid
            CROSS JOIN LATERAL unnest(k.conkey,k.confkey) WITH ORDINALITY u(i,j,n)
            JOIN pg_attribute a ON a.attrelid=src.oid AND a.attnum=u.i
            JOIN pg_attribute b ON b.attrelid=dst.oid AND b.attnum=u.j
            WHERE k.contype='f' AND src.relnamespace='public'::regnamespace
            GROUP BY k.oid,k.conname,src.relname,dst.relname
            """).ToListAsync();
        var keys = model.Tables.SelectMany(t => t.ForeignKeyConstraints.Select(f =>
            $"{f.Name}:{t.Name}({string.Join(",", f.Columns.Select(c => c.Name))})->" +
            $"{f.PrincipalTable.Name}({string.Join(",", f.PrincipalColumns.Select(c => c.Name))})"));
        Assert.Equal(keys.Order(StringComparer.Ordinal), relationships.Order(StringComparer.Ordinal));

        foreach (var property in typeof(FoundationDbContext).GetProperties()
                     .Where(p => p.PropertyType.IsGenericType && p.PropertyType.GetGenericTypeDefinition() == typeof(DbSet<>)))
        {
            var query = (IQueryable)property.GetValue(context)!;
            await query.Cast<object>().Take(1).ToListAsync();
        }
    }
}
