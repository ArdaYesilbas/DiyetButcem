// [DOĞRULAMA KODU] E-posta doğrulama ve şifre sıfırlama için 6 haneli kod üretir, gönderir ve kontrol eder.
//
// Kurallar:
// - Kod 15 dakika geçerli ve bir kez kullanılır. Aynı amaçla yeni kod istenirse yalnızca en son kod geçerlidir.
// - Bir kod için en fazla 5 tahmin: 6 haneli kod deneme yoluyla bulunamasın.
// - Aynı kişiye 60 saniyede bir, 24 saatte en fazla 5 kod (biri başkası adına sürekli kod isteyemesin).
// - Sunucunun tamamı 10 dakikada en fazla Eposta:OnDakikadaEnFazla (20) e-posta gönderir. Turkticaret'in sınırı
//   10 dakikada 25-50; aşılırsa gönderen IP 60 dakika engellenir, o sırada kimseye kod gidemez.
// - Veritabanına kodun kendisi değil, HMAC-SHA256 özeti yazılır.
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using DiyetButcemApi.Data;
using DiyetButcemApi.Models;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Services;

public enum GonderimDurumu
{
    Gonderildi,

    /// <summary>Son koddan bu yana 60 saniye geçmedi.</summary>
    Bekle,

    /// <summary>Bu kişiye 24 saatte gidebilecek kod sayısı doldu.</summary>
    GunlukSinir,

    /// <summary>Sunucunun 10 dakikalık toplam e-posta sınırı doldu; birkaç dakika sonra yer açılır.</summary>
    GenelSinir,

    /// <summary>Posta sunucusu e-postayı kabul etmedi ya da ulaşılamadı.</summary>
    Hata
}

public record GonderimSonucu(GonderimDurumu Durum, int BekleSaniye = 0);

public enum KodDurumu
{
    Dogru,
    Hatali,
    SuresiDoldu,

    /// <summary>Bu kod için tahmin hakkı bitti.</summary>
    DenemeBitti,

    /// <summary>Hiç kod istenmemiş ya da son kod zaten kullanılmış.</summary>
    KodYok
}

public record KodKontrolSonucu(KodDurumu Durum, int KalanDeneme = 0);

public class DogrulamaKoduServisi(
    AppDbContext db,
    IEpostaGonderici epostaGonderici,
    EpostaAyarlari epostaAyarlari,
    JwtAyarlari jwtAyarlari,
    ILogger<DogrulamaKoduServisi> logger)
{
    public const int GecerlilikDakika = 15;
    public const int EnFazlaDeneme = 5;
    public const int KisiBasinaGunlukKod = 5;
    public static readonly TimeSpan TekrarGondermeAraligi = TimeSpan.FromSeconds(60);
    public static readonly TimeSpan GonderimPenceresi = TimeSpan.FromMinutes(10);

    /// <summary>
    /// HMAC anahtarı JWT anahtarından türetilir; ayrıca bir gizli bilgi saklamak gerekmez.
    /// Başına eklenen metin, aynı anahtarın iki farklı iş için aynen kullanılmasını önler.
    /// </summary>
    private readonly byte[] _hmacAnahtari =
        SHA256.HashData(Encoding.UTF8.GetBytes("DiyetButcem/dogrulama-kodu/" + jwtAyarlari.Anahtar));

    /// <summary>Yeni bir kod üretip kullanıcının e-postasına gönderir.</summary>
    public async Task<GonderimSonucu> GonderAsync(Kullanici kullanici, string amac)
    {
        var simdi = DateTime.UtcNow;
        var birGunOnce = simdi.AddDays(-1);

        // İki günden eski kodlar artık hiçbir sayımda kullanılmıyor; tablo küçük kalsın.
        var ikiGunOnce = simdi.AddDays(-2);
        await db.DogrulamaKodu.Where(k => k.OlusturmaTarihi < ikiGunOnce).ExecuteDeleteAsync();

        // Bu kişiye bu amaçla son 24 saatte gönderilen kodların zamanları, yeniden eskiye.
        var sonKodlar = await db.DogrulamaKodu
            .Where(k => k.KullaniciId == kullanici.KullaniciId && k.Amac == amac && k.OlusturmaTarihi > birGunOnce)
            .OrderByDescending(k => k.OlusturmaTarihi)
            .Select(k => k.OlusturmaTarihi)
            .ToListAsync();

        if (sonKodlar.Count > 0 && simdi - sonKodlar[0] < TekrarGondermeAraligi)
        {
            return new GonderimSonucu(GonderimDurumu.Bekle, SaniyeYukari(TekrarGondermeAraligi - (simdi - sonKodlar[0])));
        }

        if (sonKodlar.Count >= KisiBasinaGunlukKod)
        {
            // En eski kodun üstünden 24 saat geçince yeni kod istenebilir.
            return new GonderimSonucu(GonderimDurumu.GunlukSinir, SaniyeYukari(sonKodlar[^1].AddDays(1) - simdi));
        }

        if (await PencereBeklemesiAsync() is int pencereBeklemesi)
        {
            logger.LogWarning("10 dakikalık e-posta sınırı ({Sinir}) doldu; yeni kod {Saniye} sn sonra gönderilebilir.",
                epostaAyarlari.OnDakikadaEnFazla, pencereBeklemesi);
            return new GonderimSonucu(GonderimDurumu.GenelSinir, pencereBeklemesi);
        }

        var kod = RandomNumberGenerator.GetInt32(0, 1_000_000).ToString("D6", CultureInfo.InvariantCulture);
        var kayit = new DogrulamaKodu
        {
            KullaniciId = kullanici.KullaniciId,
            Amac = amac,
            KodHash = Ozetle(kullanici.KullaniciId, amac, kod),
            OlusturmaTarihi = simdi,
            BitisTarihi = simdi.AddMinutes(GecerlilikDakika)
        };
        db.DogrulamaKodu.Add(kayit);
        await db.SaveChangesAsync();

        try
        {
            await epostaGonderici.GonderAsync(
                EpostaSablonlari.Kod(amac, kullanici.Email, kullanici.AdSoyad, kod, GecerlilikDakika));
        }
        catch (Exception ex)
        {
            // Gitmeyen kodun kaydı silinir: kullanıcı 60 saniye beklemeden tekrar deneyebilir,
            // günlük sayıma da girmez.
            logger.LogError(ex, "Kod e-postası gönderilemedi. Kullanıcı: {KullaniciId}, amaç: {Amac}",
                kullanici.KullaniciId, amac);
            db.DogrulamaKodu.Remove(kayit);
            await db.SaveChangesAsync();
            return new GonderimSonucu(GonderimDurumu.Hata);
        }

        return new GonderimSonucu(GonderimDurumu.Gonderildi);
    }

    /// <summary>
    /// Sunucunun 10 dakikalık gönderim penceresi doluysa kaç saniye sonra yer açılacağı; dolu değilse null.
    /// Başarısız gönderimlerin kaydı silindiği için yalnızca gerçekten giden (ya da o an gönderilen) e-postalar sayılır.
    /// </summary>
    public async Task<int?> PencereBeklemesiAsync()
    {
        var simdi = DateTime.UtcNow;
        var pencereBasi = simdi - GonderimPenceresi;
        var penceredekiler = await db.DogrulamaKodu
            .Where(k => k.OlusturmaTarihi > pencereBasi)
            .Select(k => k.OlusturmaTarihi)
            .ToListAsync();

        if (penceredekiler.Count < epostaAyarlari.OnDakikadaEnFazla)
        {
            return null;
        }

        // Penceredeki en eski e-posta 10 dakikayı doldurunca bir yer açılır.
        return SaniyeYukari(penceredekiler.Min() + GonderimPenceresi - simdi);
    }

    /// <summary>Kullanıcının girdiği kodu en son gönderilen kodla karşılaştırır. Doğruysa kod kullanılmış sayılır.</summary>
    public async Task<KodKontrolSonucu> KontrolEtAsync(int kullaniciId, string amac, string kod)
    {
        var simdi = DateTime.UtcNow;
        var son = await db.DogrulamaKodu
            .AsNoTracking()
            .Where(k => k.KullaniciId == kullaniciId && k.Amac == amac)
            .OrderByDescending(k => k.DogrulamaKoduId)
            .FirstOrDefaultAsync();

        if (son is null || son.KullanimTarihi is not null)
        {
            return new KodKontrolSonucu(KodDurumu.KodYok);
        }

        if (son.BitisTarihi <= simdi)
        {
            return new KodKontrolSonucu(KodDurumu.SuresiDoldu);
        }

        // Tahmin hakkı karşılaştırmadan önce, tek bir UPDATE ile düşülür. Aynı anda gelen istekler de
        // 5 hakkı aşamaz: hak bitmişse UPDATE hiçbir satırı değiştirmez.
        var dusuldu = await db.DogrulamaKodu
            .Where(k => k.DogrulamaKoduId == son.DogrulamaKoduId
                        && k.KullanimTarihi == null
                        && k.DenemeSayisi < EnFazlaDeneme)
            .ExecuteUpdateAsync(s => s.SetProperty(k => k.DenemeSayisi, k => (byte)(k.DenemeSayisi + 1)));
        if (dusuldu == 0)
        {
            return new KodKontrolSonucu(KodDurumu.DenemeBitti);
        }

        if (!CryptographicOperations.FixedTimeEquals(Ozetle(kullaniciId, amac, kod), son.KodHash))
        {
            var kalan = EnFazlaDeneme - (son.DenemeSayisi + 1);
            return kalan > 0
                ? new KodKontrolSonucu(KodDurumu.Hatali, kalan)
                : new KodKontrolSonucu(KodDurumu.DenemeBitti);
        }

        // Kod bir kez kullanılır. Aynı kod aynı anda iki kez gelirse yalnızca biri kabul edilir.
        var kullanildi = await db.DogrulamaKodu
            .Where(k => k.DogrulamaKoduId == son.DogrulamaKoduId && k.KullanimTarihi == null)
            .ExecuteUpdateAsync(s => s.SetProperty(k => k.KullanimTarihi, simdi));

        return new KodKontrolSonucu(kullanildi == 1 ? KodDurumu.Dogru : KodDurumu.KodYok);
    }

    /// <summary>Kodun özeti: kullanıcıya ve amaca bağlı. Başka birinin ya da başka amacın koduyla eşleşmez.</summary>
    private byte[] Ozetle(int kullaniciId, string amac, string kod) =>
        HMACSHA256.HashData(_hmacAnahtari, Encoding.UTF8.GetBytes($"{amac}:{kullaniciId}:{kod}"));

    private static int SaniyeYukari(TimeSpan sure) => Math.Max(1, (int)Math.Ceiling(sure.TotalSeconds));
}
