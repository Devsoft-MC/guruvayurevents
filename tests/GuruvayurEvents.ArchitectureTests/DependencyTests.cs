using GuruvayurEvents.Application;
using GuruvayurEvents.Domain;
using Xunit;

namespace GuruvayurEvents.ArchitectureTests;

public sealed class DependencyTests
{
    [Fact]
    public void DomainHasNoProjectDependencies()
    {
        var projectReferences = GetProjectReferences(typeof(DomainAssembly).Assembly);

        Assert.Empty(projectReferences);
    }

    [Fact]
    public void ApplicationDoesNotDependOnOuterLayers()
    {
        var projectReferences = GetProjectReferences(typeof(ApplicationAssembly).Assembly);

        Assert.DoesNotContain("GuruvayurEvents.Api", projectReferences);
        Assert.DoesNotContain("GuruvayurEvents.Infrastructure", projectReferences);
        Assert.DoesNotContain("GuruvayurEvents.Web", projectReferences);
    }

    private static string[] GetProjectReferences(System.Reflection.Assembly assembly) =>
        assembly
            .GetReferencedAssemblies()
            .Select(reference => reference.Name)
            .Where(name => name is not null && name.StartsWith("GuruvayurEvents", StringComparison.Ordinal))
            .Cast<string>()
            .Order(StringComparer.Ordinal)
            .ToArray();
}

