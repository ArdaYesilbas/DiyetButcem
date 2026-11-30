# DiyetBütçem

Diyetisyenin verdiği listeyi bütçene, alerjilerine ve sevmediğin besinlere göre gün gün haftalık ya da aylık plana çeviren Android uygulaması.

- Liste fotoğrafla çekilir ya da elle girilir; uygulama içindeki besinleri ve miktarları tanır.
- Kullanıcı bütçesini, plan süresini (1 hafta / 1 ay), alerjilerini ve sevmediği besinleri girer.
- Pahalı ya da uygun olmayan besinler aynı besin grubundan, yakın kalori ve proteindeki seçeneklerle değiştirilir; miktarlar asla azaltılmaz.
- Plan için tahmini maliyet ve alışveriş listesi çıkar. Beğenilmeyen bir kalem işaretlenirse yerine yenisi gelir.

Uygulama diyetisyenin yerine geçmez. Alerji kesin yasaktır, "sevmiyorum" esnek bir tercihtir.

## Durum

Geliştirme sürüyor. Şu an depoda veritabanı şeması ve temel veriler var; .NET API ve Flutter uygulaması sonraki commit'lerde gelecek.

## Nasıl çalışır

```
Flutter uygulaması ──HTTPS + JWT──▶ .NET 10 Web API ──EF Core──▶ MS SQL
                                          │
                                          └── yalnızca liste fotoğrafı ──▶ LLM (JSON şeması)
```

- **Uygulama (Flutter):** Ekranlar, `StatefulWidget` + `setState`, token güvenli depoda (`flutter_secure_storage`). Fotoğrafı yüklemeden önce küçültür.
- **API (.NET 10, controller tabanlı):** JWT ve roller (Admin, Uye), plan oluşturma ve besin değiştirme, LLM'e vekillik, hız sınırı.
- **Veritabanı (SQL Server):** Database First. Tablolar `veritabani/` klasöründeki scriptlerle kurulur, C# sınıfları scaffold ile üretilir.
- **LLM yalnızca listeyi okur, hesap yapmaz.** Bütçe ve besin hesabı veritabanındaki değerlerle API'de yapılır; telefon modele hiç bağlanmaz, anahtar sunucuda durur.

## Klasörler

```
veritabani/   01_tablolar.sql (15 tablo), 02_temel_veri.sql (roller, besin grupları, 14 alerjen)
api/          .NET 10 Web API (gelecek)
mobil/        Flutter uygulaması (gelecek)
Docs/         CalismaDuzeni.md
```

## Veritabanını kurma (SSMS)

1. Yerelde `DiyetButcemDb` adında boş bir veritabanı oluştur (hostingde Plesk'te açtığın veritabanını kullan).
2. O veritabanı seçiliyken `veritabani/01_tablolar.sql` dosyasını çalıştır.
3. Ardından `veritabani/02_temel_veri.sql` dosyasını çalıştır.

## Gizli bilgiler

Bağlantı dizesi, JWT anahtarı ve LLM anahtarı bu depoya girmez. Yerelde `api/appsettings.Local.json`, sunucuda `api/appsettings.Production.json` dosyasında durur; ikisi de `.gitignore` içindedir. Android imza anahtarı (`.jks`) ve `key.properties` da depoya girmez.

## Kaynaklar

- Besin değerleri: [TürKomp](https://turkomp.tarimorman.gov.tr/), ulusal gıda kompozisyon veri tabanı.
- Fiyatlar: [Market Fiyatı](https://marketfiyati.org.tr/) sitesindeki zincir market fiyatlarından elle toplanır.
- Alerjenler: Türk Gıda Kodeksi etiketleme yönetmeliğindeki 14 alerjen grubu.

Mobil Uygulama Geliştirme dersinin (Arka-Yüz Yazılım Geliştirme) final projesi olarak geliştiriliyor.
