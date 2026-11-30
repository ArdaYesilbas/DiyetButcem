// [GİRİŞ KODU] API'nin başlangıcı: servis kayıtları ve istek hattı.

var builder = WebApplication.CreateBuilder(args);

// Gizli ayarlar (bağlantı dizesi, ileride JWT ve LLM anahtarları) git'e girmeyen bu dosyada durur.
// Örnek içerik: appsettings.Local.ornek.json
builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true);

builder.Services.AddControllers();
builder.Services.AddOpenApi();

// Scaffold'dan sonra eklenecek: AppDbContext kaydı (UseSqlServer), JWT doğrulama, CORS,
// Swagger arayüzü ve hız sınırı. Scaffold projenin derlenmesini beklediği için
// AppDbContext'e şimdiden başvurulmuyor.

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseAuthorization();

app.MapControllers();

app.Run();
