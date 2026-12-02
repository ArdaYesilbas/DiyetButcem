# DiyetBütçem

Diyetisyenin verdiği listeyi bütçene, alerjilerine ve sevmediğin besinlere göre gün gün haftalık ya da aylık plana çeviren Android uygulaması.

- Liste fotoğrafla çekilir ya da elle girilir; uygulama içindeki besinleri ve miktarları tanır.
- Kullanıcı bütçesini, plan süresini (1 hafta / 1 ay), alerjilerini ve sevmediği besinleri girer.
- Pahalı ya da uygun olmayan besinler aynı besin grubundan, yakın kalori ve proteindeki seçeneklerle değiştirilir; miktarlar asla azaltılmaz.
- Plan için tahmini maliyet ve alışveriş listesi çıkar. Beğenilmeyen bir kalem işaretlenirse yerine yenisi gelir.

Uygulama diyetisyenin yerine geçmez. Alerji kesin yasaktır, "sevmiyorum" esnek bir tercihtir.

## Durum

Geliştirme sürüyor. Kayıt, giriş, oturum yenileme ve çıkış hazır: API uçları ve Flutter'da açılış, giriş, kayıt ve
ana ekran. API 2 Aralık 2026'dan beri `https://api.ardayesilbas.com.tr` adresinde yayında (Turkticaret, Windows
Plesk, SQL Server 2022). Sıradaki adımlar: profil (bütçe, alerjiler, sevilmeyenler) ve besin veritabanı.

## API uçları

| Yöntem | Adres | Ne yapar |
| --- | --- | --- |
| POST | `/api/auth/kayit` | Yeni üye kaydı; 201 ve token'lar döner, aynı e-posta 409 |
| POST | `/api/auth/login` | E-posta ve şifreyle giriş; 200 ve token'lar, hatalı bilgi 401 |
| POST | `/api/auth/yenile` | Refresh token ile yeni token çifti; kullanılan refresh token iptal edilir |
| POST | `/api/auth/cikis` | Refresh token'ı iptal eder |
| GET | `/api/auth/me` | Token'ın sahibi olan kullanıcı (JWT gerekli) |
| GET | `/api/durum` | API ayakta mı |

Kayıt ve giriş aynı IP'den dakikada 10 istekle sınırlı. Geliştirmede bütün uçlar `http://localhost:5000/swagger`
adresinden denenebilir.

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
api/          .NET 10 Web API (controller tabanlı); Models/ ve Data/ scaffold ile üretilir
mobil/        Flutter uygulaması (flutter create ile oluşturulur, kodu lib/ altında)
Docs/         Kurulum.md, Yayinlama.md, CalismaDuzeni.md, SonrakiCommitMesaji.txt
```

## Kurulum

Veritabanını SSMS'te kurmak, API'yi çalıştırmak ve scaffold ile modelleri üretmek için adım adım rehber:
[Docs/Kurulum.md](Docs/Kurulum.md).

API'yi sunucuya (Turkticaret, Windows Plesk) yüklemek için: [Docs/Yayinlama.md](Docs/Yayinlama.md).
API sunucuda `https://api.ardayesilbas.com.tr` adresinde çalışır; uygulamanın yayın derlemesi bu adrese bağlanır.

## Gizli bilgiler

Bağlantı dizesi, sunucunun JWT anahtarı ve LLM anahtarı bu depoya girmez. Yerelde `api/appsettings.Local.json`, sunucuda `api/appsettings.Production.json` dosyasında durur; ikisi de `.gitignore` içindedir. `api/appsettings.Development.json`'daki JWT anahtarı yalnızca bilgisayarda geliştirme içindir; API sunucuda bu anahtarla başlamayı reddeder. Android imza anahtarı (`.jks`) ve `key.properties` da depoya girmez.

## Kaynaklar

- Besin değerleri: [TürKomp](https://turkomp.tarimorman.gov.tr/), ulusal gıda kompozisyon veri tabanı.
- Fiyatlar: [Market Fiyatı](https://marketfiyati.org.tr/) sitesindeki zincir market fiyatlarından elle toplanır.
- Alerjenler: Türk Gıda Kodeksi etiketleme yönetmeliğindeki 14 alerjen grubu.

Mobil Uygulama Geliştirme dersinin (Arka-Yüz Yazılım Geliştirme) final projesi olarak geliştiriliyor.
