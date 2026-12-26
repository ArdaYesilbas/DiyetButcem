// [HESAP SİLME] Kullanıcıyı ve ona ait bütün verileri kalıcı olarak siler (Google Play'in hesap silme kuralı, KVKK).
//
// Silinenler: hesap (ad soyad, e-posta, şifre özeti, Google kimliği), oturumlar, doğrulama kodları, bütçe ve dönem,
// alerjiler, sevmediği besinler, diyet listeleri ve kalemleri, planlar ve kalemleri, fotoğraf okuma kayıtları.
// Listeler ve planlar uygulamada yumuşak silinir (Silindi = 1); burada onlar da gerçekten silinir.
using DiyetButcemApi.Data;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Services;

public class HesapSilici(AppDbContext db, ILogger<HesapSilici> logger)
{
    /// <summary>Hesabı siler. Hesap zaten yoksa false döner.</summary>
    public async Task<bool> SilAsync(int kullaniciId, CancellationToken iptal = default)
    {
        // Bağlantı koparsa işlem baştan yeniden denenir (Program.cs: EnableRetryOnFailure); bunun için işlem,
        // EF Core'un yürütme stratejisinin içinde açılır.
        var strateji = db.Database.CreateExecutionStrategy();
        var silindi = await strateji.ExecuteAsync(async () =>
        {
            await using var islem = await db.Database.BeginTransactionAsync(iptal);

            // Planlar listelere, plan kalemleri liste kalemlerine bağlıdır ve bu bağlar kendiliğinden silinmez
            // (ON DELETE NO ACTION). Bu yüzden önce planlar, sonra listeler silinir.
            await db.PlanKalemi.Where(k => k.DiyetPlani.KullaniciId == kullaniciId).ExecuteDeleteAsync(iptal);
            await db.DiyetPlani.Where(p => p.KullaniciId == kullaniciId).ExecuteDeleteAsync(iptal);
            await db.ListeKalemi.Where(k => k.DiyetListesi.KullaniciId == kullaniciId).ExecuteDeleteAsync(iptal);
            await db.DiyetListesi.Where(l => l.KullaniciId == kullaniciId).ExecuteDeleteAsync(iptal);

            // Kalanlar (oturumlar, kodlar, tercihler, alerjiler, sevmedikler, okuma kayıtları) veritabanında
            // ON DELETE CASCADE ile kullanıcıyla birlikte silinir.
            var adet = await db.Kullanici.Where(k => k.KullaniciId == kullaniciId).ExecuteDeleteAsync(iptal);

            await islem.CommitAsync(iptal);
            return adet == 1;
        });

        if (silindi)
        {
            // E-posta ya da ad günlüğe yazılmaz; yalnızca numara.
            logger.LogInformation("Hesap ve verileri silindi. Kullanıcı: {KullaniciId}", kullaniciId);
        }

        return silindi;
    }
}
