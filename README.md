# DiyetBütçem

Diyetisyenin verdiği listeyi bütçene, alerjilerine ve sevmediğin besinlere göre gün gün haftalık ya da aylık plana çeviren Android uygulaması.

- Liste fotoğrafla çekilir ya da elle girilir; uygulama içindeki besinleri ve miktarları tanır.
- Kullanıcı bütçesini, plan süresini (1 hafta / 1 ay), alerjilerini ve sevmediği besinleri girer.
- Pahalı ya da uygun olmayan besinler aynı besin grubundan, yakın kalori ve proteindeki seçeneklerle değiştirilir; miktarlar asla azaltılmaz.
- Plan için tahmini maliyet ve alışveriş listesi çıkar. Beğenilmeyen bir kalem işaretlenirse yerine yenisi gelir.

Uygulama diyetisyenin yerine geçmez. Alerji kesin yasaktır, "sevmiyorum" esnek bir tercihtir.

## Durum

Geliştirme sürüyor. Hazır olanlar: kayıt, giriş, oturum yenileme ve çıkış; e-posta doğrulama (6 haneli kod) ve
"şifremi unuttum"; profil (ad, bütçe, haftalık/aylık dönem, açık rızayla alerjiler, sevmediği besinler);
140 besinlik veritabanı (TürKomp ve USDA değerleri, ev ölçüleri, alerjenler, marketfiyati.org.tr fiyatları).
API 2 Aralık 2026'dan beri `https://api.ardayesilbas.com.tr` adresinde yayında (Turkticaret, Windows Plesk,
SQL Server 2022). Sıradaki adımlar: diyet listesini okuma ve bütçeye göre plan.

## API uçları

| Yöntem | Adres | Ne yapar |
| --- | --- | --- |
| POST | `/api/auth/kayit` | Yeni üye kaydı; 201 ve token'lar döner, aynı e-posta 409 |
| POST | `/api/auth/login` | E-posta ve şifreyle giriş; 200 ve token'lar, hatalı bilgi 401 |
| POST | `/api/auth/yenile` | Refresh token ile yeni token çifti; kullanılan refresh token iptal edilir |
| POST | `/api/auth/cikis` | Refresh token'ı iptal eder |
| GET | `/api/auth/me` | Token'ın sahibi olan kullanıcı (JWT gerekli) |
| POST | `/api/auth/dogrulama-kodu-gonder` | E-posta doğrulama kodunu yeniden gönderir (JWT gerekli) |
| POST | `/api/auth/eposta-dogrula` | 6 haneli kodu doğrular, yeni token'lar döner (JWT gerekli) |
| POST | `/api/auth/sifre-sifirlama-kodu` | Şifre sıfırlama kodu gönderir; e-posta kayıtlı olsun olmasın 204 |
| POST | `/api/auth/sifre-sifirla` | Kodla yeni şifre; bütün eski oturumlar kapanır, yeni token'lar döner |
| GET | `/api/profil` | Ad, e-posta, bütçe, dönem, alerjiler, sevmediği besinler (doğrulanmış e-posta gerekli) |
| PUT | `/api/profil` | Ad, bütçe ve dönemi günceller |
| PUT | `/api/profil/alerjenler` | Alerjenleri değiştirir; liste doluysa açık rıza (KVKK) zorunlu |
| PUT | `/api/profil/sevmediklerim` | Sevmediği besinleri değiştirir; planlarda bu besinler önerilmez |
| GET | `/api/alerjenler` | Seçilebilecek 14 alerjen |
| GET | `/api/besinler?ara=&grupId=` | Besinler: değerler, ev ölçüleri, alerjenler, fiyat; arama Türkçe harf farkı gözetmez |
| GET | `/api/besinler/gruplar` | Besin grupları ve besin sayıları |
| GET | `/api/durum` | API ayakta mı |

Kayıt, giriş ve şifre sıfırlama aynı IP'den dakikada toplam 10 istekle sınırlı. Kodlar 15 dakika geçerli, bir koda en
fazla 5 tahmin; aynı hesaba 60 saniyede bir, günde en fazla 5 kod gider. Sunucu, hostingin kuralına uymak için
10 dakikada en fazla 20 e-posta gönderir. Geliştirmede bütün uçlar `http://localhost:5000/swagger` adresinden
denenebilir; orada e-posta gönderilmez, kodlar API'nin çıktısına yazılır.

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
veritabani/   01_tablolar.sql (15 tablo), 02_temel_veri.sql (roller, besin grupları, 14 alerjen),
              03_eposta_dogrulama.sql (e-posta doğrulama ve şifre sıfırlama kodları),
              04_besinler.sql (140 besin: değerler, ev ölçüleri, alerjenler, fiyatlar)
veritabani/kaynak/  04'ü üreten script ve kaynak verileri (TürKomp, USDA, marketfiyati.org.tr)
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

Bağlantı dizesi, sunucunun JWT anahtarı, e-posta hesabının şifresi ve LLM anahtarı bu depoya girmez. Yerelde `api/appsettings.Local.json`, sunucuda `api/appsettings.Production.json` dosyasında durur; ikisi de `.gitignore` içindedir. `api/appsettings.Development.json`'daki JWT anahtarı yalnızca bilgisayarda geliştirme içindir; API sunucuda bu anahtarla başlamayı reddeder. Android imza anahtarı (`.jks`) ve `key.properties` da depoya girmez.

## Kaynaklar

- Besin değerleri: TürKomp, Ulusal Gıda Kompozisyon Veri Tabanı, versiyon 1.0, <https://turkomp.tarimorman.gov.tr/>
  (Türkiye'ye özgü 26 besin; ticari olmayan kullanım) ve [USDA FoodData Central](https://fdc.nal.usda.gov/),
  SR Legacy (diğer besinler; kamu malı).
- Fiyatlar: [Market Fiyatı](https://marketfiyati.org.tr/) sitesindeki zincir market fiyatlarının ortancası (4 Aralık 2026).
- Yöntem ve kaynak dosyaları: [veritabani/kaynak/README.md](veritabani/kaynak/README.md).
- Alerjenler: Türk Gıda Kodeksi etiketleme yönetmeliğindeki 14 alerjen grubu.

Mobil Uygulama Geliştirme dersinin (Arka-Yüz Yazılım Geliştirme) final projesi olarak geliştiriliyor.
