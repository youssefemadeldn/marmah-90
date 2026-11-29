using FluentAssertions;
using Marmah90.Data.Entities;
using Marmah90.Repository.Repositories;
using Marmah90.Services.Helper;
using Marmah90.WebAPI.Helpers;
using NetArchTest.Rules;

namespace Marmah90.WebAPI.Tests.Architecture;

public class ArchitectureLayeringTests
{
    [Fact]
    public void Data_does_not_depend_on_upper_layers()
    {
        var result = Types.InAssembly(typeof(AppUser).Assembly).ShouldNot()
            .HaveDependencyOnAny("Marmah90.Repository", "Marmah90.Services", "Marmah90.WebAPI").GetResult();
        result.IsSuccessful.Should().BeTrue();
    }

    [Fact]
    public void Repository_does_not_depend_on_Services_or_WebAPI()
    {
        var result = Types.InAssembly(typeof(GenericRepository<,>).Assembly).ShouldNot()
            .HaveDependencyOnAny("Marmah90.Services", "Marmah90.WebAPI").GetResult();
        result.IsSuccessful.Should().BeTrue();
    }

    [Fact]
    public void Services_do_not_depend_on_WebAPI()
    {
        var result = Types.InAssembly(typeof(ServiceResult).Assembly).ShouldNot()
            .HaveDependencyOn("Marmah90.WebAPI").GetResult();
        result.IsSuccessful.Should().BeTrue();
    }

    [Fact]
    public void Controllers_do_not_use_the_DbContext_directly()
    {
        var result = Types.InAssembly(typeof(ServiceRegistration).Assembly)
            .That().HaveNameEndingWith("Controller").ShouldNot()
            .HaveDependencyOn("Marmah90.Data.Contexts").GetResult();
        result.IsSuccessful.Should().BeTrue();
    }

    [Fact]
    public void Dtos_do_not_reference_entities_or_EF()
    {
        var result = Types.InAssembly(typeof(ServiceResult).Assembly)
            .That().ResideInNamespaceContaining(".Dtos").ShouldNot()
            .HaveDependencyOnAny("Marmah90.Data.Entities", "Microsoft.EntityFrameworkCore").GetResult();
        result.IsSuccessful.Should().BeTrue();
    }
}
