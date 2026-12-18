// [GEMİNİ] Google'ın Gemini API'sine fotoğraf ve talimat gönderip JSON yanıtı alır.
// Modeller sırayla denenir: model bulunamazsa (404), kotası dolmuşsa (429) ya da Google yoğunsa (500/503) sonraki.
using System.Diagnostics;
using System.Net;
using System.Text;
using System.Text.Json;

namespace DiyetButcemApi.Services;

public enum GeminiDurumu
{
    Tamam,
    /// <summary>Anahtar ya da model ayarlanmamış.</summary>
    Kapali,
    /// <summary>Bütün modellerin kotası dolu.</summary>
    KotaDoldu,
    /// <summary>Google'a ulaşılamadı, zaman aşımı ya da anahtar geçersiz.</summary>
    Ulasilamadi,
    /// <summary>Yanıt geldi ama içinde metin yok (ör. güvenlik filtresi).</summary>
    BosYanit
}

public record GeminiSonucu(GeminiDurumu Durum, string? Metin = null, string? Model = null);

public class GeminiIstemcisi(HttpClient http, YapayZekaAyarlari ayarlar, ILogger<GeminiIstemcisi> logger)
{
    // Bir okuma bütün modellerde en fazla bu kadar sürsün; telefondaki bekleme süresi bundan uzun.
    private static readonly TimeSpan ToplamSure = TimeSpan.FromSeconds(75);

    public async Task<GeminiSonucu> GorselOkuAsync(string talimat, byte[] gorsel, string mimeTuru, CancellationToken iptal)
    {
        if (!ayarlar.Tanimli)
        {
            return new GeminiSonucu(GeminiDurumu.Kapali);
        }

        var govde = new
        {
            contents = new[]
            {
                new
                {
                    role = "user",
                    parts = new object[]
                    {
                        new { inlineData = new { mimeType = mimeTuru, data = Convert.ToBase64String(gorsel) } },
                        new { text = talimat }
                    }
                }
            },
            generationConfig = new { responseMimeType = "application/json" }
        };
        var json = JsonSerializer.Serialize(govde);

        var sure = Stopwatch.StartNew();
        var kotaDoldu = false;
        foreach (var model in ayarlar.Modeller)
        {
            var kalan = ToplamSure - sure.Elapsed;
            if (kalan <= TimeSpan.FromSeconds(5))
            {
                break;
            }

            using var zaman = CancellationTokenSource.CreateLinkedTokenSource(iptal);
            zaman.CancelAfter(kalan);
            using var istek = new HttpRequestMessage(HttpMethod.Post,
                $"v1beta/models/{Uri.EscapeDataString(model)}:generateContent")
            {
                Content = new StringContent(json, Encoding.UTF8, "application/json")
            };
            istek.Headers.Add("x-goog-api-key", ayarlar.Anahtar);

            HttpResponseMessage yanit;
            try
            {
                yanit = await http.SendAsync(istek, zaman.Token);
            }
            catch (OperationCanceledException) when (!iptal.IsCancellationRequested)
            {
                logger.LogWarning("Gemini {Model} zamanında yanıt vermedi ({Saniye:0} sn).", model, sure.Elapsed.TotalSeconds);
                return new GeminiSonucu(GeminiDurumu.Ulasilamadi);
            }
            catch (HttpRequestException ex)
            {
                logger.LogWarning(ex, "Gemini'ye ulaşılamadı.");
                return new GeminiSonucu(GeminiDurumu.Ulasilamadi);
            }

            using (yanit)
            {
                if (yanit.IsSuccessStatusCode)
                {
                    var metin = MetniCikar(await yanit.Content.ReadAsStringAsync(iptal));
                    logger.LogInformation("Gemini {Model} {Saniye:0.0} sn'de yanıt verdi.", model, sure.Elapsed.TotalSeconds);
                    return metin is null
                        ? new GeminiSonucu(GeminiDurumu.BosYanit, Model: model)
                        : new GeminiSonucu(GeminiDurumu.Tamam, metin, model);
                }

                // Hata gövdesinde anahtar yer almaz; ne olduğunu görmek için günlüğe yazılır (kısaltılarak).
                var hata = await yanit.Content.ReadAsStringAsync(iptal);
                if (hata.Length > 500)
                {
                    hata = hata[..500];
                }

                var kod = yanit.StatusCode;
                if (kod is HttpStatusCode.NotFound or HttpStatusCode.TooManyRequests
                    or HttpStatusCode.InternalServerError or HttpStatusCode.ServiceUnavailable)
                {
                    kotaDoldu |= kod == HttpStatusCode.TooManyRequests;
                    logger.LogWarning("Gemini {Model} {Kod} döndü, sıradaki model denenecek: {Hata}", model, (int)kod, hata);
                    continue;
                }

                // 400 (istek hatalı), 401/403 (anahtar geçersiz ya da kapalı): başka model denemek işe yaramaz.
                logger.LogError("Gemini {Model} {Kod} döndü: {Hata}", model, (int)kod, hata);
                return new GeminiSonucu(GeminiDurumu.Ulasilamadi);
            }
        }

        return new GeminiSonucu(kotaDoldu ? GeminiDurumu.KotaDoldu : GeminiDurumu.Ulasilamadi);
    }

    /// <summary>
    /// Yanıttaki ilk adayın metin parçalarını birleştirir. Modelin "düşünce" parçaları alınmaz. Metin yoksa null.
    /// </summary>
    public static string? MetniCikar(string yanitJson)
    {
        using var belge = JsonDocument.Parse(yanitJson);
        if (!belge.RootElement.TryGetProperty("candidates", out var adaylar)
            || adaylar.ValueKind != JsonValueKind.Array || adaylar.GetArrayLength() == 0
            || !adaylar[0].TryGetProperty("content", out var icerik)
            || !icerik.TryGetProperty("parts", out var parcalar) || parcalar.ValueKind != JsonValueKind.Array)
        {
            return null;
        }

        var metin = new StringBuilder();
        foreach (var parca in parcalar.EnumerateArray())
        {
            if (parca.TryGetProperty("thought", out var dusunce) && dusunce.ValueKind == JsonValueKind.True)
            {
                continue;
            }

            if (parca.TryGetProperty("text", out var yazi) && yazi.ValueKind == JsonValueKind.String)
            {
                metin.Append(yazi.GetString());
            }
        }

        return metin.Length == 0 ? null : metin.ToString();
    }
}
