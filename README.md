# DiyetBütçem

Diyetisyenin verdiği listeyi bütçene, alerjilerine ve sevmediğin besinlere göre gün gün haftalık ya da aylık plana çeviren Android uygulaması.

- Liste fotoğrafla çekilir ya da elle girilir; uygulama içindeki besinleri ve miktarları tanır.
- Kullanıcı bütçesini, plan süresini (1 hafta / 1 ay), alerjilerini ve sevmediği besinleri girer.
- Pahalı ya da uygun olmayan besinler aynı besin grubundan, yakın kalori ve proteindeki seçeneklerle değiştirilir; miktarlar asla azaltılmaz.
- Plan için tahmini maliyet ve alışveriş listesi çıkar. Beğenilmeyen bir kalem işaretlenirse yerine yenisi gelir.

Uygulama diyetisyenin yerine geçmez. Alerji kesin yasaktır, "sevmiyorum" esnek bir tercihtir.

## Durum

Geliştirme sürüyor. Hazır olanlar: kayıt, giriş (e-posta ve şifre ya da Google hesabı), oturum yenileme ve çıkış;
e-posta doğrulama (6 haneli kod) ve "şifremi unuttum"; profil (ad, bütçe, haftalık/aylık dönem, açık rızayla
alerjiler, sevmediği ve kesin kaçındığı besinler); 140 besinlik veritabanı (TürKomp ve USDA değerleri, ev ölçüleri,
alerjenler, marketfiyati.org.tr fiyatları); diyet listesi (fotoğraftan okuma ya da elle giriş, düzenleme);
bütçeye göre 7 ya da 30 günlük plan (Planım ekranı); plandaki bir besini elle değiştirme; planın ya da bir haftasının
alışveriş listesi; uygulamadan ya da web'den hesap silme ve gizlilik politikası. API 2 Aralık 2026'dan beri
`https://api.ardayesilbas.com.tr` adresinde yayında (Turkticaret, Windows Plesk, SQL Server 2022). Sıradaki adım:
Google Play kapalı testi.

## API uçları

| Yöntem | Adres | Ne yapar |
| --- | --- | --- |
| POST | `/api/auth/kayit` | Yeni üye kaydı; 201 ve token'lar döner, aynı e-posta 409 |
| POST | `/api/auth/login` | E-posta ve şifreyle giriş; 200 ve token'lar, hatalı bilgi 401 |
| POST | `/api/auth/google` | Google kimlik belgesiyle giriş ya da kayıt (yeni hesapta 201); e-posta doğrulanmış sayılır |
| POST | `/api/auth/yenile` | Refresh token ile yeni token çifti; kullanılan refresh token iptal edilir |
| POST | `/api/auth/cikis` | Refresh token'ı iptal eder |
| GET | `/api/auth/me` | Token'ın sahibi olan kullanıcı (JWT gerekli) |
| POST | `/api/auth/dogrulama-kodu-gonder` | E-posta doğrulama kodunu yeniden gönderir (JWT gerekli) |
| POST | `/api/auth/eposta-dogrula` | 6 haneli kodu doğrular, yeni token'lar döner (JWT gerekli) |
| POST | `/api/auth/sifre-sifirlama-kodu` | Şifre sıfırlama kodu gönderir; e-posta kayıtlı olsun olmasın 204 |
| POST | `/api/auth/sifre-sifirla` | Kodla yeni şifre; bütün eski oturumlar kapanır, yeni token'lar döner |
| DELETE | `/api/auth/hesap` | Hesabı ve bütün verileri (listeler, planlar, tercihler, oturumlar) kalıcı olarak siler (JWT gerekli) |
| POST | `/api/auth/hesap-silme-kodu` | Web'den hesap silme: e-postaya 6 haneli kod gönderir; e-posta kayıtlı olsun olmasın 204 |
| POST | `/api/auth/hesap-sil` | Web'den hesap silme: e-posta ve kod doğruysa hesabı ve bütün verileri siler |
| GET | `/api/profil` | Ad, e-posta, bütçe, dönem, alerjiler, sevmediği besinler (doğrulanmış e-posta gerekli) |
| PUT | `/api/profil` | Ad, bütçe ve dönemi günceller |
| PUT | `/api/profil/alerjenler` | Alerjenleri değiştirir; liste doluysa açık rıza (KVKK) zorunlu |
| PUT | `/api/profil/sevmediklerim` | Sevmediği besinleri değiştirir; `kesinIdleri`ndekiler hiçbir planda yer almaz, diğerleri mümkünse değişir |
| GET | `/api/alerjenler` | Seçilebilecek 14 alerjen |
| GET | `/api/besinler?ara=&grupId=` | Besinler: değerler, ev ölçüleri, alerjenler, fiyat; arama Türkçe harf farkı gözetmez |
| GET | `/api/besinler/gruplar` | Besin grupları ve besin sayıları |
| GET | `/api/listeler` | Kullanıcının diyet listeleri (kalem ve eksik kalem sayısıyla) |
| GET | `/api/listeler/{id}` | Liste ve öğün öğün kalemleri |
| POST | `/api/listeler` | Yeni liste (elle ya da fotoğraftan okunup düzeltilmiş); gram ev ölçüsünden hesaplanır |
| PUT | `/api/listeler/{id}` | Listeyi verilen hâliyle değiştirir |
| DELETE | `/api/listeler/{id}` | Listeyi siler (yapılmış planlar durur) |
| POST | `/api/listeler/oku` | Liste fotoğrafını Gemini ile okur, kaydedilmemiş taslak döner; açık onay ister. Kişi başı günde 10 liste (liste çıkmayan fotoğraf sayılmaz), en fazla 30 deneme |
| GET | `/api/planlar` | Kullanıcının planları |
| GET | `/api/planlar/{id}` | Plan: gün gün öğünler, gramlar, maliyetler, değişen besinler ve nedenleri |
| POST | `/api/planlar` | Listeden bütçeye göre plan; `Idempotency-Key` başlığıyla tekrar denemek ikinci plan açmaz |
| DELETE | `/api/planlar/{id}` | Planı siler |
| GET | `/api/planlar/{id}/kalemler/{kalemId}/secenekler` | Plandaki besinin yerine konabilecek besinler, en uygunu önce (listedeki besin, aynı tür) |
| PUT | `/api/planlar/{id}/kalemler/{kalemId}` | Plandaki besini seçilenle değiştirir (bir gün ya da bütün günler); maliyet yeniden hesaplanır |
| GET | `/api/planlar/{id}/alisveris?hafta=` | Alışveriş listesi: planın ya da bir haftasının besinleri, markette alınacak miktar (adet, kg, L) ve tahmini tutar |
| GET | `/gizlilik`, `/hesap-silme` | Tarayıcıda açılan gizlilik politikası ve hesap silme sayfaları (Google Play bu adresleri ister) |
| GET | `/api/durum` | API ayakta mı |

Kayıt, giriş (Google dahil) ve şifre sıfırlama aynı IP'den dakikada toplam 10 istekle sınırlı. Kodlar 15 dakika geçerli, bir koda en
fazla 5 tahmin; aynı hesaba 60 saniyede bir, günde en fazla 5 kod gider. Sunucu, hostingin kuralına uymak için
10 dakikada en fazla 20 e-posta gönderir. Geliştirmede bütün uçlar `http://localhost:5000/swagger` adresinden
denenebilir; orada e-posta gönderilmez, kodlar API'nin çıktısına yazılır.

## Nasıl çalışır

```
Flutter uygulaması ──HTTPS + JWT──▶ .NET 10 Web API ──EF Core──▶ MS SQL
                                          │
                                          └── yalnızca liste fotoğrafı ──▶ Gemini (JSON yanıt)
```

- **Uygulama (Flutter):** Ekranlar, `StatefulWidget` + `setState`, token güvenli depoda (`flutter_secure_storage`). Fotoğrafı yüklemeden önce küçültür.
- **API (.NET 10, controller tabanlı):** JWT ve roller (Admin, Uye), plan oluşturma ve besin değiştirme, LLM'e vekillik, hız sınırı.
- **Veritabanı (SQL Server):** Database First. Tablolar `veritabani/` klasöründeki scriptlerle kurulur, C# sınıfları scaffold ile üretilir.
- **Fotoğraf önce telefonda denetlenir.** Google ML Kit ile telefonda (internetsiz) yazı okunur; öğün, ölçü ya da besin adı gibi en az iki ipucu yoksa kullanıcıya sorulur, böylece liste olmayan fotoğraf sunucuya gitmez.
- **Yapay zekâ yalnızca listeyi okur, hesap yapmaz.** Fotoğraf, içindeki konum ve cihaz bilgileri silinerek Gemini'ye gider ve saklanmaz; kullanıcı her seferinde onay verir. Bütçe ve besin hesabı veritabanındaki değerlerle API'de yapılır; telefon modele hiç bağlanmaz, anahtar sunucuda durur.
- **Plan motoru (`api/Planlama/PlanMotoru.cs`):** Listedeki "veya"lı seçenekler günlere sırayla dağılır. Alerjen içeren ve kesin kaçınılan besinler aynı gruptan, enerjisinin protein/yağ/karbonhidrat dağılımı ve porsiyondaki proteini yakın bir besinle değişir (yoksa plandan çıkar); sevilmeyenler mümkünse değişir. Aynı besinin başka çeşidi (kırmızı yerine yeşil mercimek) ancak başka aday yoksa seçilir. Fotoğraftan okumada ana malzemesi belli yemekler o besinle eklenir ("1 kase mercimek çorbası" ≈ 40 g kuru kırmızı mercimek); böylece sevilmeyen besin yemekte de değişir. Plan bütçeyi aşarsa en çok tasarruf sağlayan besinden başlayarak yalnızca aynı alt türden (balık yerine balık, kuruyemiş yerine kuruyemiş), planda olmayan, daha ucuz besinler seçilir; tam tahıl yine tam tahılla değişir. Yağlar, salata sebzeleri ve çeşniler bütçe için değişmez; planın %1'inden az kazandıran değişim yapılmaz. Kalori hep aynı kalır: miktarlar azaltılmaz. Vegan, vejetaryen ve ketojenik listelerde yalnızca türe uygun besin önerilir.
- **Elle değiştirme:** Planım'da bir besine dokununca aynı kurallarla (alerjen, kesin kaçınılan ve sevilmeyen besin yok; kalori dağılımı ve protein yakın) en fazla 6 seçenek gelir; önce aynı alt tür, plan listedeki besini değiştirmişse ilk seçenek listedeki besin. Değişiklik bir günde ya da aynı satırın bütün günlerinde yapılır; istenirse eski besin "sevmediklerim"e eklenir.
- **Alışveriş listesi (`api/Planlama/AlisverisHesabi.cs`):** Plandaki gramlar besin besin toplanır; yumurta, domates gibi adetle alınanlar adet, süt litre, diğerleri gram ya da kilogram olarak yukarı yuvarlanır. Tutar, alınacak miktarın market fiyatıdır. "Aldım" işaretleri yalnızca telefonda durur.
- **Hesap silme:** Uygulamada Profil → Hesabımı sil; uygulamaya giremeyen kullanıcı `https://api.ardayesilbas.com.tr/hesap-silme` sayfasında e-postasına gelen kodla siler. Hesapla birlikte listeler, planlar, tercihler, alerjiler, okuma kayıtları ve oturumlar da silinir.

## Klasörler

```
veritabani/   01_tablolar.sql (15 tablo), 02_temel_veri.sql (roller, besin grupları, 14 alerjen),
              03_eposta_dogrulama.sql (e-posta doğrulama ve şifre sıfırlama kodları),
              04_besinler.sql (140 besin: değerler, ev ölçüleri, alerjenler, fiyatlar),
              05_google_liste_plan.sql (Google ile giriş, kesin kaçınılan besinler, fotoğraf okuma sınırı),
              06_hesap_silme.sql (web'den hesap silme kodu)
veritabani/kaynak/  04'ü üreten script ve kaynak verileri (TürKomp, USDA, marketfiyati.org.tr)
api/          .NET 10 Web API (controller tabanlı); Models/ ve Data/ scaffold ile üretilir, Planlama/ plan motoru
              ve alışveriş hesabı, Sayfalar/ gizlilik politikası ve hesap silme sayfaları (DLL'e gömülür)
mobil/        Flutter uygulaması (flutter create ile oluşturulur, kodu lib/ altında)
Docs/         Kurulum.md, CalismaDuzeni.md, SonrakiCommitMesaji.txt
```

## Kurulum

Veritabanını SSMS'te kurmak, API'yi çalıştırmak ve scaffold ile modelleri üretmek için adım adım rehber:
[Docs/Kurulum.md](Docs/Kurulum.md).

Sunucuya yükleme rehberi sunucu bilgileri içerdiği için depoda tutulmaz; Arda'nın bilgisayarında durur.
API sunucuda `https://api.ardayesilbas.com.tr` adresinde çalışır; uygulamanın yayın derlemesi bu adrese bağlanır.

## Gizli bilgiler

Bağlantı dizesi, sunucunun JWT anahtarı, e-posta hesabının şifresi ve Gemini API anahtarı bu depoya girmez. Google ile giriş için yalnızca OAuth istemci kimliği kullanılır; gizli değildir ve `api/appsettings.json` ile `mobil/lib/sabitler.dart`'ta durur (istemci "secret"ı hiç kullanılmaz). Yerelde `api/appsettings.Local.json`, sunucuda `api/appsettings.Production.json` dosyasında durur; ikisi de `.gitignore` içindedir. `api/appsettings.Development.json`'daki JWT anahtarı yalnızca bilgisayarda geliştirme içindir; API sunucuda bu anahtarla başlamayı reddeder. Android imza anahtarı (`.jks`) ve `key.properties` da depoya girmez.

## Kaynaklar

- Besin değerleri: TürKomp, Ulusal Gıda Kompozisyon Veri Tabanı, versiyon 1.0, <https://turkomp.tarimorman.gov.tr/>
  (Türkiye'ye özgü 26 besin; ticari olmayan kullanım) ve [USDA FoodData Central](https://fdc.nal.usda.gov/),
  SR Legacy (diğer besinler; kamu malı).
- Fiyatlar: [Market Fiyatı](https://marketfiyati.org.tr/) sitesindeki zincir market fiyatlarının ortancası (4 Aralık 2026).
- Yöntem ve kaynak dosyaları: [veritabani/kaynak/README.md](veritabani/kaynak/README.md).
- Alerjenler: Türk Gıda Kodeksi etiketleme yönetmeliğindeki 14 alerjen grubu.

Mobil Uygulama Geliştirme dersinin (Arka-Yüz Yazılım Geliştirme) final projesi olarak geliştiriliyor.
