// [GİRİŞ KODU] API'nin başlangıcı: servis kayıtları ve istek hattı.
using System.Text;
using System.Threading.RateLimiting;
using DiyetButcemApi.Data;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;

var builder = WebApplication.CreateBuilder(args);

// Ayarların kaynağı:
// - Bilgisayarda (Development): appsettings.Local.json. Git'e girmez, örneği appsettings.Local.ornek.json.
// - Sunucuda (Production): appsettings.Production.json. Git'e girmez, örneği appsettings.Production.ornek.json.
//   ASP.NET Core bu dosyayı ortam adına göre kendisi okur.
if (builder.Environment.IsDevelopment())
{
    builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true);
}

var baglanti = builder.Configuration.GetConnectionString("Varsayilan");
if (string.IsNullOrWhiteSpace(baglanti))
{
    throw new InvalidOperationException(builder.Environment.IsDevelopment()
        ? "ConnectionStrings:Varsayilan boş. api klasöründe appsettings.Local.ornek.json dosyasını " +
          "appsettings.Local.json adıyla kopyala."
        : "ConnectionStrings:Varsayilan boş. Sunucuda API klasöründeki appsettings.Production.json dosyasını " +
          "kontrol et (örneği appsettings.Production.ornek.json).");
}

var jwtAyarlari = builder.Configuration.GetSection(JwtAyarlari.Bolum).Get<JwtAyarlari>() ?? new JwtAyarlari();
jwtAyarlari.Dogrula(builder.Environment.IsDevelopment());

builder.Services.AddSingleton(jwtAyarlari);

// Doğrulama ve şifre sıfırlama kodlarını gönderen e-posta hesabı. Sunucuda zorunlu; bilgisayarda Eposta bölümü
// yoksa e-posta gönderilmez, kodlar bu pencerenin çıktısına yazılır (hostingin gönderim kotası harcanmaz).
var epostaAyarlari = builder.Configuration.GetSection(EpostaAyarlari.Bolum).Get<EpostaAyarlari>() ?? new EpostaAyarlari();
epostaAyarlari.Dogrula(builder.Environment.IsDevelopment());
builder.Services.AddSingleton(epostaAyarlari);
if (epostaAyarlari.Tanimli)
{
    builder.Services.AddSingleton<IEpostaGonderici, SmtpEpostaGonderici>();
}
else
{
    builder.Services.AddSingleton<IEpostaGonderici, KonsolEpostaGonderici>();
}

builder.Services.AddDbContext<AppDbContext>(o => o.UseSqlServer(baglanti, sql => sql
    // EF Core'un ürettiği SQL, SQL Server 2019 seviyesinde (150) kalsın: hem sunucudaki SQL Server 2022
    // hem bilgisayardaki LocalDB bunu destekler.
    .UseCompatibilityLevel(150)
    // Sunucuda veritabanı ayrı bir makinede; kısa ağ kopmalarında işlem en fazla 3 kez yeniden denenir.
    .EnableRetryOnFailure(3)));
builder.Services.AddScoped<TokenService>();
builder.Services.AddScoped<DogrulamaKoduServisi>();
builder.Services.AddScoped<HesapSilici>();

// Google ile giriş: Google Cloud'daki web istemcisinin kimliği appsettings.json'da (gizli değil). Boşsa uç 503 döner.
var googleAyarlari = builder.Configuration.GetSection(GoogleAyarlari.Bolum).Get<GoogleAyarlari>() ?? new GoogleAyarlari();
builder.Services.AddSingleton(googleAyarlari);
builder.Services.AddSingleton<GoogleKimlikDogrulayici>();

// Diyet listesi fotoğrafını okuyan Gemini API. Anahtar yalnızca appsettings.Local/Production.json'da durur;
// yoksa fotoğraftan okuma 503 döner, elle giriş çalışır.
var yapayZekaAyarlari = builder.Configuration.GetSection(YapayZekaAyarlari.Bolum).Get<YapayZekaAyarlari>()
    ?? new YapayZekaAyarlari();
builder.Services.AddSingleton(yapayZekaAyarlari);
builder.Services.AddHttpClient<GeminiIstemcisi>(c =>
{
    c.BaseAddress = new Uri("https://generativelanguage.googleapis.com/");
    c.Timeout = TimeSpan.FromSeconds(90);
});

builder.Services.AddControllers();

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o =>
    {
        o.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidIssuer = jwtAyarlari.Issuer,
            ValidateAudience = true,
            ValidAudience = jwtAyarlari.Audience,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtAyarlari.Anahtar)),
            ClockSkew = TimeSpan.FromMinutes(1)
        };
    });
builder.Services.AddAuthorization(o =>
{
    // Profil, liste ve plan uçları: erişim token'ında "eposta_dogrulandi": "true" olmalı, yoksa 403.
    o.AddPolicy(Politika.EpostaDogrulanmis, p => p
        .RequireAuthenticatedUser()
        .RequireClaim(Politika.EpostaDogrulandiClaim, "true"));
});

// Kayıt, giriş ve şifre sıfırlama uçları için istek sınırı (aynı IP'den dakikada toplam 10). Aşılırsa 429 döner.
builder.Services.AddRateLimiter(o =>
{
    o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    // Uygulama geri sayım gösterebilsin diye kaç saniye bekleneceği hem Retry-After başlığında
    // hem gövdede gönderilir.
    o.OnRejected = async (baglam, iptal) =>
    {
        var saniye = 60;
        if (baglam.Lease.TryGetMetadata(MetadataName.RetryAfter, out var sure))
        {
            saniye = Math.Max(1, (int)Math.Ceiling(sure.TotalSeconds));
        }

        baglam.HttpContext.Response.Headers["Retry-After"] = saniye.ToString();
        await baglam.HttpContext.Response.WriteAsJsonAsync(
            new { mesaj = "Çok fazla deneme yaptın. Biraz bekleyip tekrar dene.", bekleSaniye = saniye },
            iptal);
    };
    o.AddPolicy(HizSiniri.Kimlik, baglam => RateLimitPartition.GetFixedWindowLimiter(
        baglam.Connection.RemoteIpAddress?.ToString() ?? "bilinmiyor",
        _ => new FixedWindowRateLimiterOptions { PermitLimit = 10, Window = TimeSpan.FromMinutes(1) }));
});

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v1", new OpenApiInfo { Title = "DiyetBütçem API", Version = "v1" });
    c.AddSecurityDefinition("bearer", new OpenApiSecurityScheme
    {
        Type = SecuritySchemeType.Http,
        Scheme = "bearer",
        BearerFormat = "JWT",
        Description = "Giriş yanıtındaki accessToken değerini yapıştır (başına Bearer yazma)."
    });
    c.AddSecurityRequirement(document => new OpenApiSecurityRequirement
    {
        [new OpenApiSecuritySchemeReference("bearer", document)] = []
    });
});

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    // Swagger yalnızca geliştirmede açık: http://localhost:5000/swagger
    app.UseSwagger();
    app.UseSwaggerUI();
}
else
{
    // Geliştirmede emülatör http://10.0.2.2:5000 ile bağlanır; sunucuda her şey HTTPS.
    app.UseHttpsRedirection();
}

// Mobil uygulama tarayıcı olmadığı için CORS gerekmiyor.
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

app.Run();
