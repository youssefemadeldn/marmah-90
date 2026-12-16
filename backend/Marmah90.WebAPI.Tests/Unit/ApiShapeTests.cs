using System.Net.Http.Headers;
using System.Text.RegularExpressions;
using FluentAssertions;
using Marmah90.WebAPI.Tests.Common;

namespace Marmah90.WebAPI.Tests.Unit;

/// <summary>
/// The test that makes "the API did not move" a fact rather than a hope.
///
/// It drives the real pipeline with a fixed clock and a fixed data set and compares the response
/// body of the six endpoints the plan names against fixtures captured from the commit before
/// phase B. A byte difference is a defect in this phase, not an accepted change.
/// </summary>
[Collection(ApiShapeCollection.Name)]
public class ApiShapeTests : IAsyncLifetime
{
    private readonly ApiShapeHost _host = new();

    public Task InitializeAsync()
    {
        _ = _host.CreateClient();
        _host.Seed();
        return Task.CompletedTask;
    }

    public Task DisposeAsync()
    {
        _host.Dispose();
        return Task.CompletedTask;
    }

    private async Task<string> GetAsync(string path, string token)
    {
        using var client = _host.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        using var response = await client.GetAsync(path);
        var body = await response.Content.ReadAsStringAsync();
        response.IsSuccessStatusCode.Should().BeTrue($"{path} answered {(int)response.StatusCode}: {body}");
        return body;
    }

    // The response envelope stamps the moment it was written, which differs on every response by
    // nature. It is the only field normalised away; everything the endpoint actually answers is
    // compared byte for byte.
    private static readonly Regex TimestampPattern = new("\"timestamp\":\"[^\"]*\"", RegexOptions.Compiled);

    private static string Normalise(string body) => TimestampPattern.Replace(body, "\"timestamp\":\"<time>\"");

    private static string FixturePath(string name)
        => Path.Combine(AppContext.BaseDirectory, "Fixtures", "api-shape", $"{name}.json");

    private async Task AssertUnchangedAsync(string name, string path, string token)
    {
        var body = await GetAsync(path, token);

        if (Environment.GetEnvironmentVariable("CAPTURE_API_SHAPE") == "1")
        {
            Directory.CreateDirectory(Path.GetDirectoryName(FixturePath(name))!);
            await File.WriteAllTextAsync(FixturePath(name), body);
            return;
        }

        File.Exists(FixturePath(name)).Should().BeTrue($"the fixture {name} has to exist to compare against");
        var expected = Normalise(await File.ReadAllTextAsync(FixturePath(name)));
        Normalise(body).Should().Be(expected,
            $"GET {path} has to answer byte-identically to the pre-phase-B build");
    }

    [Fact]
    public async Task Every_public_endpoint_answers_byte_identically_to_the_pre_phase_b_build()
    {
        // One host and one data set for all six, so the comparison is against exactly the same
        // state every time.
        await AssertUnchangedAsync("pitch", "/api/v1/pitch", _host.PlayerToken);
        // Added 16 December 2026, with the cover field already in the payload. The clubs endpoint was
        // unpinned until now, so its baseline starts at this commit and not at the pre-phase-B one; that
        // is said plainly rather than dressed up as a comparison.
        await AssertUnchangedAsync("clubs", "/api/v1/clubs", _host.PlayerToken);
        await AssertUnchangedAsync("slots-days",
            $"/api/v1/slots/days?from={ApiShapeHost.TodayDate:yyyy-MM-dd}&to={ApiShapeHost.TodayDate.AddDays(13):yyyy-MM-dd}",
            _host.PlayerToken);
        await AssertUnchangedAsync("slots",
            $"/api/v1/slots?date={ApiShapeHost.TodayDate:yyyy-MM-dd}", _host.PlayerToken);
        await AssertUnchangedAsync("bookings-mine", "/api/v1/bookings/mine?scope=upcoming", _host.PlayerToken);
        await AssertUnchangedAsync("admin-settings", "/api/v1/admin/settings", _host.AdminToken);
        await AssertUnchangedAsync("admin-schedule",
            $"/api/v1/admin/schedule?date={ApiShapeHost.TodayDate:yyyy-MM-dd}", _host.AdminToken);
    }
}
