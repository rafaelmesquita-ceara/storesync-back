using System.Security.Claims;
using FluentAssertions;
using StoreSyncBack.Auth;
using Xunit;

namespace StoreSyncBack.Tests.Unit.Auth
{
    public class ClaimsPrincipalExtensionsTests
    {
        private static ClaimsPrincipal Principal(params Claim[] claims) =>
            new(new ClaimsIdentity(claims, "Bearer"));

        [Fact]
        public void GetUserId_ClaimSub_RetornaGuid()
        {
            var id = Guid.NewGuid();

            Principal(new Claim("sub", id.ToString())).GetUserId().Should().Be(id);
        }

        [Fact]
        public void GetUserId_ClaimNameIdentifier_RetornaGuid()
        {
            // o JwtBearer mapeia "sub" para NameIdentifier por padrão
            var id = Guid.NewGuid();

            Principal(new Claim(ClaimTypes.NameIdentifier, id.ToString())).GetUserId().Should().Be(id);
        }

        [Fact]
        public void GetUserId_SemClaim_RetornaNull()
        {
            Principal().GetUserId().Should().BeNull();
        }

        [Fact]
        public void GetUserId_ClaimInvalida_RetornaNull()
        {
            Principal(new Claim("sub", "nao-e-guid")).GetUserId().Should().BeNull();
        }

        [Theory]
        [InlineData("admin", true)]
        [InlineData("Admin", true)]
        [InlineData("vendedor", false)]
        public void IsAdmin_ConformePapel(string role, bool esperado)
        {
            Principal(new Claim(ClaimTypes.Role, role)).IsAdmin().Should().Be(esperado);
        }
    }
}
