using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using FluentAssertions;
using Marmah90.Data.Contexts;
using Marmah90.Data.Enums;
using Marmah90.Data.Tenancy;
using Marmah90.WebAPI.Tests.Common;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Marmah90.WebAPI.Tests.Unit;

// Register Your Club: the one write anyone on the internet can make. It must land as a club that
// no player can see, with what the applicant typed, and nothing else created along the way.
public class ClubRequestTests : IClassFixture<ApiShapeHost>
{
    private readonly ApiShapeHost _host;

    public ClubRequestTests(ApiShapeHost host)
    {
        _host = host;
        _ = _host.CreateClient();
        _host.Seed();
    }

    private static object Request(string name = "Zamalek Sporting Club") => new
    {
        clubName = name,
        contactPhone = "01000000000",
        addressLine = "12 Nile Street",
        city = "Giza",
        contactName = "Applicant One",
        contactEmail = "applicant@example.test",
        note = "Two pitches, open in the evening",
    };

    [Fact]
    public async Task A_request_lands_as_a_pending_club_with_what_the_applicant_typed()
    {
        using var client = _host.CreateClient();
        using var response = await client.PostAsJsonAsync("/api/v1/club-requests", Request());
        var raw = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.Created, raw);

        using var body = JsonDocument.Parse(raw);
        var clubId = Guid.Parse(body.RootElement.GetProperty("data").GetProperty("clubId").GetString()!);
        body.RootElement.GetProperty("data").GetProperty("responseDays").GetInt32().Should().Be(2);

        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var club = await db.Clubs.SingleAsync(c => c.Id == clubId);
        club.Status.Should().Be(ClubStatus.PENDING);
        club.ContactName.Should().Be("Applicant One");
        club.ContactEmail.Should().Be("applicant@example.test");
        club.Note.Should().Be("Two pitches, open in the evening");
        club.City.Should().Be("Giza");

        // A pending club still gets its pitch and settings row, so approving it needs no extra step.
        (await db.Pitches.CountAsync(p => p.ClubId == clubId)).Should().Be(1);
        (await db.PitchSettings.CountAsync(s => s.ClubId == clubId)).Should().Be(1);
    }

    [Fact]
    public async Task A_request_without_a_usable_email_is_refused()
    {
        using var client = _host.CreateClient();
        using var response = await client.PostAsJsonAsync("/api/v1/club-requests", new
        {
            clubName = "Bad Club", contactPhone = "01000000000", addressLine = "x",
            city = "Cairo", contactName = "Nobody", contactEmail = "not-an-email",
        });
        response.StatusCode.Should().Be(HttpStatusCode.UnprocessableEntity);
    }

    [Fact]
    public async Task A_request_leaves_an_audit_row_with_no_actor()
    {
        using var client = _host.CreateClient();
        using var response = await client.PostAsJsonAsync("/api/v1/club-requests", Request("Audit Athletic"));
        var body = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.Created, body);
        using var parsed = JsonDocument.Parse(body);
        var clubId = Guid.Parse(parsed.RootElement.GetProperty("data").GetProperty("clubId").GetString()!);

        using var scope = _host.Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<IClubContext>().SetCrossTenant(true);
        var db = scope.ServiceProvider.GetRequiredService<Marmah90DbContext>();
        var audit = await db.AuditLogs.SingleAsync(a => a.ClubId == clubId);

        audit.Action.Should().Be("club.requested");
        audit.ActorUserId.Should().BeNull("an applicant has no account");
        audit.Payload.Should().Contain("Applicant One");
    }
}
