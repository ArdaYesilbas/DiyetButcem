// [GEMİNİ] Google'ın Gemini API'sine fotoğraf ve talimat gönderip JSON yanıtı alır.
// Modeller sırayla denenir: model bulunamazsa (404), kotası dolmuşsa (429), Google yoğunsa (500/503/504) ya da model
// zamanında yanıt vermezse sonraki. Modelin düşünme düzeyi düşük tutulur (YapayZeka:DusunmeDuzeyi, "low"): liste
// okumak uzun düşünmeyi gerektirmez; varsayılan düzeyde ("medium") okuma bir dakikayı geçip zaman aşımına düşüyordu.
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

/// <summary>Okumanın sonucu. Ayrinti: denenen modellerin sonuç kodları ("503, 429, zaman aşımı"); sorun ararken işe yarar.</summary>
public record GeminiSonucu(GeminiDurumu Durum, string? Metin = null, string? Model = null, string? Ayrinti = null);

public class GeminiIstemcisi(HttpClient http, YapayZekaAyarlari ayarlar, ILogger<GeminiIstemcisi> logger)
{
    // Bir okuma bütün modellerde en fazla bu kadar sürsün; telefondaki bekleme süresi (130 sn) bundan uzun.
    private static readonly TimeSpan ToplamSure = TimeSpan.FromSeconds(100);

    // Bir model en fazla bu kadar beklenir; yanıt vermezse kalan sürede sıradaki model denenir.
    private static readonly TimeSpan ModelBasinaSure = TimeSpan.FromSeconds(55);

    public async Task<GeminiSonucu> GorselOkuAsync(string talimat, byte[] gorsel, string mimeTuru, CancellationToken iptal)
    {
        if (!ayarlar.Tanimli)
        {
            return new GeminiSonucu(GeminiDurumu.Kapali);
        }

        var icerik = new[]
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
        };
        var jsonDusunmesiz = JsonSerializer.Serialize(new
        {
            contents = icerik,
            generationConfig = new { responseMimeType = "application/json" }
        });
        var dusunmeGonder = !string.IsNullOrWhiteSpace(ayarlar.DusunmeDuzeyi);
        var jsonDusunmeli = dusunmeGonder
            ? JsonSerializer.Serialize(new
            {
                contents = icerik,
                generationConfig = new
                {
                    responseMimeType = "application/json",
                    thinkingConfig = new { thinkingLevel = ayarlar.DusunmeDuzeyi.Trim() }
                }
            })
            : jsonDusunmesiz;

        var sure = Stopwatch.StartNew();
        var kotaDoldu = false;
        var kodlar = new List<string>();
        for (var i = 0; i < ayarlar.Modeller.Count; i++)
        {
            var model = ayarlar.Modeller[i];
            var kalan = ToplamSure - sure.Elapsed;
            if (kalan <= TimeSpan.FromSeconds(10))
            {
                break;
            }

            var denemeBasi = sure.Elapsed;
            using var zaman = CancellationTokenSource.CreateLinkedTokenSource(iptal);
            zaman.CancelAfter(kalan < ModelBasinaSure ? kalan : ModelBasinaSure);
            using var istek = new HttpRequestMessage(HttpMethod.Post,
                $"v1beta/models/{Uri.EscapeDataString(model)}:generateContent")
            {
                Content = new StringContent(dusunmeGonder ? jsonDusunmeli : jsonDusunmesiz, Encoding.UTF8, "application/json")
            };
            istek.Headers.Add("x-goog-api-key", ayarlar.Anahtar);

            HttpResponseMessage yanit;
            try
            {
                yanit = await http.SendAsync(istek, zaman.Token);
            }
            catch (OperationCanceledException) when (!iptal.IsCancellationRequested)
            {
                kodlar.Add("zaman aşımı");
                logger.LogWarning("Gemini {Model} {Saniye:0} sn'de yanıt vermedi (düşünme: {Duzey}), sıradaki model denenecek.",
                    model, (sure.Elapsed - denemeBasi).TotalSeconds, dusunmeGonder ? ayarlar.DusunmeDuzeyi : "varsayılan");
                continue;
            }
            catch (HttpRequestException ex)
            {
                kodlar.Add("bağlantı");
                logger.LogWarning(ex, "Gemini {Model} için Google'a bağlanılamadı.", model);
                continue;
            }

            using (yanit)
            {
                if (yanit.IsSuccessStatusCode)
                {
                    var yanitJson = await yanit.Content.ReadAsStringAsync(iptal);
                    var metin = MetniCikar(yanitJson);
                    // Süre ve token sayıları, okumanın neden uzun sürdüğünü anlamak için (düşünce mi, çıktı mı).
                    logger.LogInformation(
                        "Gemini {Model} {Saniye:0.0} sn'de yanıt verdi (toplam {Toplam:0.0} sn, düşünme: {Duzey}, {Token}).",
                        model, (sure.Elapsed - denemeBasi).TotalSeconds, sure.Elapsed.TotalSeconds,
                        dusunmeGonder ? ayarlar.DusunmeDuzeyi : "varsayılan", TokenOzeti(yanitJson));
                    return metin is null
                        ? new GeminiSonucu(GeminiDurumu.BosYanit, Model: model, Ayrinti: "boş yanıt")
                        : new GeminiSonucu(GeminiDurumu.Tamam, metin, model);
                }

                // Hata gövdesinde anahtar yer almaz; ne olduğunu görmek için günlüğe yazılır (kısaltılarak).
                var hata = await yanit.Content.ReadAsStringAsync(iptal);
                if (hata.Length > 500)
                {
                    hata = hata[..500];
                }

                var kod = yanit.StatusCode;
                kodlar.Add(((int)kod).ToString());

                // Model düşünme düzeyini kabul etmiyorsa (ör. "-latest" adı ileride başka bir modeli gösterirse) aynı
                // model bu ayar olmadan bir kez daha denenir.
                if (kod == HttpStatusCode.BadRequest && dusunmeGonder
                    && hata.Contains("thinking", StringComparison.OrdinalIgnoreCase))
                {
                    dusunmeGonder = false;
                    logger.LogWarning("Gemini {Model} düşünme düzeyini kabul etmedi, ayarsız denenecek: {Hata}", model, hata);
                    i--;
                    continue;
                }

                if (kod is HttpStatusCode.NotFound or HttpStatusCode.TooManyRequests
                    or HttpStatusCode.InternalServerError or HttpStatusCode.ServiceUnavailable
                    or HttpStatusCode.GatewayTimeout)
                {
                    kotaDoldu |= kod == HttpStatusCode.TooManyRequests;
                    logger.LogWarning("Gemini {Model} {Kod} döndü, sıradaki model denenecek: {Hata}", model, (int)kod, hata);
                    continue;
                }

                // 400 (istek hatalı), 401/403 (anahtar geçersiz ya da kapalı): başka model denemek işe yaramaz.
                logger.LogError("Gemini {Model} {Kod} döndü: {Hata}", model, (int)kod, hata);
                return new GeminiSonucu(GeminiDurumu.Ulasilamadi, Ayrinti: string.Join(", ", kodlar));
            }
        }

        var ayrinti = kodlar.Count == 0 ? "süre doldu" : string.Join(", ", kodlar);
        logger.LogWarning("Gemini okuması başarısız: {Ayrinti}", ayrinti);
        return new GeminiSonucu(kotaDoldu ? GeminiDurumu.KotaDoldu : GeminiDurumu.Ulasilamadi, Ayrinti: ayrinti);
    }

    /// <summary>Yanıttaki token sayıları: "girdi 2100, düşünce 800, çıktı 1500 token". Okunamazsa boş.</summary>
    public static string TokenOzeti(string yanitJson)
    {
        try
        {
            using var belge = JsonDocument.Parse(yanitJson);
            if (!belge.RootElement.TryGetProperty("usageMetadata", out var kullanim)
                || kullanim.ValueKind != JsonValueKind.Object)
            {
                return "";
            }

            int Say(string ad) => kullanim.TryGetProperty(ad, out var d) && d.TryGetInt32(out var n) ? n : 0;
            return $"girdi {Say("promptTokenCount")}, düşünce {Say("thoughtsTokenCount")}, " +
                   $"çıktı {Say("candidatesTokenCount")} token";
        }
        catch (JsonException)
        {
            return "";
        }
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
