# Yayın: API'yi sunucuya yükleme

Bu rehber .NET 10 API'yi Turkticaret'teki Windows Plesk hosting'e yüklemeyi anlatır. 1, 2, 3, 5, 6 ve 9. bölümler
bir kez yapılır. Kod değiştikçe yalnızca 4. ve 8. bölümler tekrarlanır.

**Durum:** API 2 Aralık 2026'dan beri `https://api.ardayesilbas.com.tr` adresinde yayında. Aşağıdaki adımlar o gün
gerçekten izlenen adımlardır. 4 Aralık 2026'da e-posta doğrulama, şifremi unuttum ve profil sürümü (9. bölüm),
aynı gün akşam besin veritabanı ve "sevmediğin besinler" sürümü yüklendi (10. bölüm).
18 Aralık 2026'da Google ile giriş, diyet listesi ve plan sürümü yüklendi (12. bölüm).

Başlamadan önce API'nin bilgisayarında çalıştığından emin ol (`Docs/Kurulum.md`, 7. bölüm).

## Sunucu bilgileri

| | |
| --- | --- |
| Firma | Turkticaret.net, Windows Plesk (IIS) |
| Plesk | `https://wplesk02-web-cl.turkticaret.net:8443` (Hesap Yönetimi'nden ya da e-postadaki bilgilerle girilir) |
| Alan adı | `ardayesilbas.com.tr` |
| API adresi | `https://api.ardayesilbas.com.tr` |
| Web sunucusunun IP adresi | `31.186.11.162` |
| Veritabanı sunucusu | `31.186.11.11` (SQL Server 2022) |
| Veritabanı | `ard126silbcomtr_diyetbutcem` (pakette 50 MB) |
| .NET | Sunucuda .NET 10 Hosting Bundle kurulu (Turkticaret desteğinin yanıtı, 2 Aralık 2026) |
| E-posta | Kodları `noreply@ardayesilbas.com.tr` gönderir (3 Aralık 2026'da açıldı). Pakette 100 e-posta hesabı, hesap başına 250 MB. Paket 30 Kasım 2027'de biter; yenilenmezse 7 gün sonra askıya alınır, 30 gün sonra hesaplar silinir |
| SMTP | `smtp.turkticaret.net`, port 465 (SSL), kullanıcı adı tam e-posta adresi (Turkticaret'in otomatik ayar dosyası `autoconfig.turkticaret.net`'ten) |
| Yapay zekâ | Gemini API, ücretsiz katman (Google AI Studio). Anahtar `appsettings.Production.json`'da `YapayZeka:Anahtar`; 11. bölüm |
| Gönderim sınırı | Hafta içi 08:00–19:00 10 dakikada 50, diğer saatlerde ve hafta sonu 10 dakikada 25 e-posta; 3 kez aşılırsa gönderen IP 60 dakika engellenir. Toplu e-posta yasak ([sözleşme](https://www.turkticaret.net/kurumsal-e-posta-sozlesmesi) md. 4.1.6–4.1.8, 4.9). API 10 dakikada en fazla 20 gönderir |

Şifreler ve anahtarlar bu dosyaya, depoya ya da sohbetlere yazılmaz; yalnızca bilgisayarındaki güvenli bir notta
ve sunucudaki `appsettings.Production.json` dosyasında durur.

## 1. Veritabanını oluştur ve tabloları kur (bir kez)

**Plesk'te:** soldan **Veritabanları** → **Veritabanı Ekle**:

1. **Veritabanı adı:** `ard126silbcomtr_diyetbutcem` (ön ek kutuda hazır gelir, sonuna `diyetbutcem` yazılır).
2. **Veritabanı Sunucusu:** `31.186.11.11 (Microsoft SQL Sunucusu, v16.00.1000)`. MariaDB'yi ve v14'ü (SQL Server
   2017) seçme.
3. **Bir veritabanı kullanıcısı oluşturun** işaretli; kullanıcı adı ör. `ard126_diyetapi`.
4. **Şifre:** **Üret**, sonra göz simgesiyle göster. İçinde `;`, `'` ya da `"` varsa yeniden üret. Güvenli notuna kaydet.
   Ekran görüntüsü almadan önce şifreyi gizle.
5. **Kullanıcının, seçilen abonelikteki tüm veritabanlarına erişimi vardır** işaretsiz kalır.
6. **Veritabanı Oluştur**.

MS SQL seçiliyken formda "Erişim kontrolü" bölümü çıkmaz (o bölüm yalnızca MariaDB içindir). Uzaktan bağlantı
sunucuda açıktır; güvenliği güçlü şifre sağlar.

**SSMS'te:**

1. **Bağlan** penceresi (Türkçe SSMS): **Sunucu Adı** `31.186.11.11`.
2. **Kimlik doğrulaması:** **SQL Server Kimlik Doğrulaması**; **Kullanıcı Adı** ve **Parola**: veritabanı kullanıcın.
3. **Veritabanı Adı:** `ard126silbcomtr_diyetbutcem`. **Şifrele** "Zorunlu" ve **Sunucu Sertifikasına Güven**
   işaretli. İstersen **Ad** `Turkticaret`, **Renk** kırmızı: bu bağlantının pencereleri kırmızı çubukla açılır,
   bilgisayardaki veritabanıyla karışmaz. **Bağlan**. Listede başka müşterilerin veritabanları da görünebilir.
4. Soldaki listede Turkticaret bağlantısını seçip **Dosya > Aç > Dosya** ile `veritabani\01_tablolar.sql`'i aç.
   Veritabanı kutusunda `ard126silbcomtr_diyetbutcem` yazdığını gör, **Yürüt** (F5). Aynısını `02_temel_veri.sql`
   için yap. **Hata Listesi**'ndeki "Geçersiz nesne adı" satırları IntelliSense'in eski hafızasıdır; **İletiler**
   sekmesinde "Komutlar başarıyla tamamlandı" yazıyorsa sorun yoktur (Ctrl+Shift+R hafızayı yeniler).
5. Kontrol (bilgisayardaki veritabanında da 14 alerjen olduğu için adını da yazdır):

   ```sql
   SELECT DB_NAME() AS Veritabani,
          (SELECT COUNT(*) FROM dbo.Yetki) AS Yetki,
          (SELECT COUNT(*) FROM dbo.BesinGrubu) AS BesinGrubu,
          (SELECT COUNT(*) FROM dbo.Alerjen) AS Alerjen;
   ```

   Sonuç: `ard126silbcomtr_diyetbutcem`, 2, 9, 14.

SSMS bağlanamazsa (bazı ağlar 1433 portunu kapatır) telefonun internet paylaşımıyla dene. Plesk'te
**Veritabanları** sayfasında veritabanının yanında **Webadmin** bağlantısı varsa scriptler tarayıcıdan da çalıştırılabilir.

## 2. api alt alan adını aç (bir kez)

Bu pakette Plesk'te "Alt Alan Adı Ekle" butonu yok; alt alan adları Turkticaret'in panelinden açılır (pakette 10
hak var).

1. Turkticaret **Hesap Yönetimi** → **Hosting İşlemleri** → **Web Hosting Paketleri** → paketin işlemlerinden
   **Subdomain Ekle**.
2. **Subdomain:** `api`. **Kök dizin:** `api.ardayesilbas.com.tr`. Bu, ana sitenin `httpdocs` klasöründen ayrı bir
   klasördür; ana sitede ne olursa olsun API etkilenmez. **+ Subdomain Ekle**.
3. Alt alan adı Plesk'te ayrı bir site olarak görünür, DNS kaydını da panel kendisi ekler (2 Aralık'ta 15 dakika
   kadar sürdü). Kontrol için tarayıcıda
   `https://dns.google/resolve?name=api.ardayesilbas.com.tr&type=A` adresini aç: yanıtta `31.186.11.162` görünmeli.
   Yurt ağında `nslookup` cevap alamadığı için kontrol tarayıcıdan yapılır.
4. Önerilir: ana alan adının **Barındırma ve DNS** sekmesinde **Her web sitesi için atanmış IIS uygulama havuzu**'nu
   aç. API kendi havuzunda çalışır ve tek başına yeniden başlatılabilir.

Turkticaret panelindeki **Domain İşlemleri** altında **DNS Güncelleme**'ye ve **DNSSEC**'e dokunma: alan adının DNS
sunucularını değiştirir, yanlış bir değer siteyi ve API'yi kapatır. Elle kayıt gerekirse yeri **DNS Pro**'dur.

## 3. SSL sertifikası (bir kez, API'yi yüklemeden önce)

Let's Encrypt doğrulama için sitenin içinden bir dosya okur. API yüklendikten sonra bütün istekleri API karşıladığı
için doğrulama takılabilir; bu yüzden sertifikayı önce al.

1. Plesk'te sitenin satırını aç → **Pano** → **Güvenlik** → **SSL/TLS sertifikaları**. Sayfada ücretli sertifikalar
   da listelenir (PositiveSSL, InstantSSL, ...); onları **satın alma**. Ücretsiz **Let's Encrypt** seçeneğini kullan.
2. Let's Encrypt penceresi: **Alan adını koru** işaretli, **Joker** işaretsiz, doğrulama yöntemi **HTTP (http-01)**.
   - `ardayesilbas.com.tr` için **"www" alt alan adı dahil edin** işaretli. Play Store'un istediği gizlilik
     politikası sayfası ana alan adında duracak.
   - `api.ardayesilbas.com.tr` için **"www" alt alan adı dahil edin** işaretsiz. `www.api` diye bir adres yok;
     işaretli kalırsa sertifika alınamaz.

   **Ücretsiz olarak alın**. Sertifika süresi dolmadan kendiliğinden yenilenir.
3. Sertifika sayfasında "HTTP'den HTTPS'ye yönlendir" anahtarı varsa aç; yoksa **Barındırma ve DNS** →
   **Barındırma**'da "HTTP'den HTTPS'ye kalıcı, SEO uyumlu 301 yönlendirme" kutusunu işaretle.
4. Kontrolü telefondan yap: adres kilit simgesiyle açılmalı. Bilgisayardaki tarayıcı sertifikadan önceki "Güvenli
   değil" durumunu bir süre hatırlayabilir; yeni sekme ya da Ctrl+F5 düzeltir.

## 4. Yayın paketini hazırla (bilgisayarda, her güncellemede)

Android Studio'da **Git > Pull**, sonra deponun ana klasöründe terminalde:

```
cd api
dotnet publish -c Release -o ..\yayin\api
cd ..
Compress-Archive -Path yayin\api\* -DestinationPath yayin\api.zip -Force
```

- Paket `C:\Users\arday_6u8w9vo\StudioProjects\DiyetButcem\yayin\api.zip` olarak oluşur, yaklaşık 27 MB'tır.
  Sunucuda .NET 10 kurulu olduğu için .NET'in kendisi pakete girmez. `yayin` klasörü git'e girmez.
- `Compress-Archive` başarılı olunca hiçbir şey yazmaz. `dir yayin` ile `api.zip`'in oluştuğu görülebilir.
- `NETSDK1057` bilgi notu bilgisayardaki varsayılan SDK'nın .NET 11 önizlemesi olmasından gelir; paket yine
  `net10.0` için derlenir, zararsızdır.
- `appsettings.Local.json`, `appsettings.Development.json` ve örnek dosyalar pakete girmez (`DiyetButcemApi.csproj`).
- Bilgisayarında `appsettings.Production.json` oluşturma; o dosya yalnızca sunucuda durur.

## 5. Dosyaları yükle (ilk kez)

1. Plesk → **Web Siteleri ve Alan Adları** → `api.ardayesilbas.com.tr` → **Dosyalar**. Dosya yöneticisinde
   `api.ardayesilbas.com.tr` klasörüne gir.
2. Plesk'in koyduğu `index.html` ve `web.config`'i işaretleyip **Sil**. Paketteki `web.config` API'yi çalıştırır.
   `App_Data` ve `.user.ini` Plesk'indir, kalsın. `.well-known` klasörü varsa dokunma.
3. Mavi **+** → **Dosya Yükle**. Dosya seçme penceresinin **Dosya adı** kutusuna tam yolu yaz:
   `C:\Users\arday_6u8w9vo\StudioProjects\DiyetButcem\yayin\api.zip`. Kısa yol (`StudioProjects\...`) bulunamaz.
   Başka yol: terminalde `explorer yayin` ile klasörü açıp zip'i dosya yöneticisinin üstüne sürükle.
4. `api.zip`'i işaretle → **Arşiv** → **Dosyaları Çıkartın**. Hedef `/api.ardayesilbas.com.tr`, **Varolan dosyaları
   değiştirin** işaretli → **Tamam**.
5. `DiyetButcemApi.dll`, `web.config` ve `appsettings.json` doğrudan bu klasörde olmalı (bir alt klasörde değil);
   yanlarında `runtimes` ve dil klasörleri de olur. `api.zip`'i sil.
6. Ayar dosyası (6. bölüm) oluşturulmadan API adresini açma. Açılırsa API hata verip öyle kalır; o durumda 6. bölümün
   4. adımıyla yeniden başlatılır.

Dosya yöneticisinde arşivden çıkarma yoksa: Plesk → **Bağlantı Bilgisi**'ndeki FTP bilgileriyle FileZilla'dan bağlan
ve `yayin\api` klasörünün içindekileri `api.ardayesilbas.com.tr` klasörüne sürükle.

## 6. Sunucunun ayar dosyası: appsettings.Production.json (bir kez)

1. Sunucu için yeni bir JWT anahtarı üret. PowerShell'de:

   ```
   $b = New-Object byte[] 48; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); [Convert]::ToBase64String($b)
   ```

   Çıkan 64 karakterlik metni kopyala. Geliştirme anahtarı (`GELISTIRME-` ile başlayan) sunucuda reddedilir.
2. Dosya yöneticisinde `api.ardayesilbas.com.tr` klasöründeyken **+** → **Dosya Oluştur** → ad:
   `appsettings.Production.json`.
3. Dosyanın adına tıkla, **Kod Düzenleyicisi** açılır. Dosya boş olduğu için düzenleme alanı sekme adının hemen
   altındaki ince satırdır; oraya tıklayıp `api\appsettings.Production.ornek.json` dosyasının içeriğini yapıştır.
   (Olmazsa dosyanın **≡** menüsünden **Metin düzenleyicide düzenle**.) `VERITABANI_KULLANICI_ADI`,
   `VERITABANI_SIFRESI` ve `BURAYA_YENI_RASTGELE_ANAHTAR` yerine kendi değerlerini yaz, **Kaydet**. Şifrede `\`
   varsa JSON'da `\\` olarak yazılır. Bu dosyanın ekran görüntüsü paylaşılmaz.
4. API adresi bu dosyadan önce hiç açılmadıysa yeniden başlatmaya gerek yok. Açıldıysa: **Barındırma ve DNS** →
   **Her web sitesi için atanmış IIS uygulama havuzu** sayfasında **Geri Dönüştür** (Recycle); bu buton yoksa
   `web.config` dosyasının sonuna boş bir satır ekleyip kaydet.
5. Kullanıcı adını, şifreyi ve JWT anahtarını bilgisayarındaki güvenli notta da sakla. Bu dosya depoda yok, git'e
   girmez.

## 7. Dene

1. Tarayıcıda `https://api.ardayesilbas.com.tr/api/durum`: `{"durum":"çalışıyor", ...}` görünmeli.
2. PowerShell'de kayıt (Swagger sunucuda kapalı, yalnızca bilgisayarda açılır):

   ```
   Invoke-RestMethod -Method Post -Uri https://api.ardayesilbas.com.tr/api/auth/kayit -ContentType "application/json" -Body '{"adSoyad":"Sunucu Deneme","email":"sunucu@ornek.com","sifre":"Deneme123"}'
   ```

   Yanıtta `accessToken` ve `refreshToken` olmalı. "SSL/TLS güvenli kanalı oluşturulamadı" hatası çıkarsa önce
   `[Net.ServicePointManager]::SecurityProtocol = 'Tls12'` yaz.
3. Yanlış şifreyle giriş; hata mesajının sunucudan JSON olarak geldiğini gösterir:

   ```
   try { Invoke-RestMethod -Method Post -Uri https://api.ardayesilbas.com.tr/api/auth/login -ContentType "application/json" -Body '{"email":"sunucu@ornek.com","sifre":"YanlisSifre1"}' } catch { $_.ErrorDetails.Message }
   ```

   Çıktı `{"mesaj":"E-posta ya da şifre hatalı."}` olmalı. HTML bir hata sayfası çıkarsa IIS'in hata sayfaları
   API'nin mesajını eziyor demektir; `web.config`'e `httpErrors existingResponse="PassThrough"` eklenir.
4. SSMS'te sunucudaki veritabanında `SELECT AdSoyad, Email, OlusturmaTarihi FROM dbo.Kullanici;`: yeni kullanıcı
   görünmeli.
5. Uygulamayı sunucuyla dene: emülatörü başlat, `mobil` klasöründe yalnızca `flutter run` yaz. Uygulama varsayılan
   olarak sunucudaki API'ye bağlanır (`mobil/lib/sabitler.dart`). Kayıt ol ve giriş yap.

## 8. Güncelleme (kod değişince)

1. 4. bölümdeki komutlarla yeni `api.zip` hazırla.
2. Veritabanında yeni tablo ya da sütun varsa önce o SQL scriptini SSMS'te sunucudaki veritabanında çalıştır.
   Yeni sürüm yeni bir ayar istiyorsa (ör. 9. bölümdeki `Eposta`) onu da yükleme öncesinde
   `appsettings.Production.json`'a ekle; eski sürüm tanımadığı ayarı yok sayar.
3. Dosya yöneticisinde `api.ardayesilbas.com.tr` klasöründe **Dosya Oluştur** → `app_offline.htm`, içine
   `Bakım yapılıyor, birazdan döneceğiz.` yaz, kaydet. API durur ve dosyalarını serbest bırakır.
4. `api.zip`'i yükle, **Arşiv** → **Dosyaları Çıkartın** (Varolan dosyaları değiştirin), zip'i sil.
5. `app_offline.htm`'yi sil; API yeni sürümle açılır. `appsettings.Production.json` pakette olmadığı için yerinde kalır.

Zip'i bilgisayardan seçmek yerine Plesk dosyayı bir adresten kendisi de indirebilir (**Yeni Ekle → URL ile dosya içe
aktar**); 19 Aralık'ta böyle yüklendi (13. bölüm, 2. adım).

## 9. E-posta doğrulama ve şifremi unuttum (bir kez)

API kayıtta e-postaya 6 haneli doğrulama kodu, "Şifremi unuttum"da şifre sıfırlama kodu gönderir. Bunun için bir
e-posta hesabı ve sunucuda o hesabın ayarları gerekir. **Sıra önemli:** 3 Aralık 2026 sürümü sunucuda `Eposta`
ayarı olmadan açılmaz; önce 1-4. adımlar, sonra yükleme.

1. **Hesabı aç:** Turkticaret panelinde hosting hizmetinin **E-posta İşlemleri** bölümünde (yoksa Plesk'te
   **Posta** → **E-posta Adresi Oluştur**) `noreply@ardayesilbas.com.tr` adresini oluştur. Şifreyi panelin
   **Oluştur** düğmesiyle üret, bilgisayarındaki güvenli notta sakla (şifrede `"` ya da `\` varsa yeniden üret).
   Bu hesap yalnızca gönderir; gelen kutusu boş kalır. Toplu duyuru için kullanılmaz (sözleşme md. 4.9).
   Panelin "gerekli DNS kayıtları" uyarısındaki beş kayıt (SPF, MX, autodiscover, autoconfig, SRV) alan adında
   zaten var; DNS'e bir şey eklemek gerekmez.
2. **SMTP bilgileri:** Turkticaret'in giden sunucusu `smtp.turkticaret.net`, port `465` (SSL); kullanıcı adı tam
   adrestir. Bunlar örnek dosyada hazır, değiştirmek gerekmez.
3. **Sunucunun ayar dosyasına ekle:** dosya yöneticisinde `appsettings.Production.json`'u Kod Düzenleyicisi ile aç.
   `Jwt` bölümünün kapanan `}` işaretinden sonra virgül koyup `Eposta` bölümünü ekle. Dosyanın son hâli şöyle
   görünmeli (değerler kendi bilgilerin):

   ```json
   {
     "ConnectionStrings": { "Varsayilan": "..." },
     "Jwt": { "Anahtar": "..." },
     "Eposta": {
       "Sunucu": "smtp.turkticaret.net",
       "Port": 465,
       "KullaniciAdi": "noreply@ardayesilbas.com.tr",
       "Sifre": "E_POSTA_HESABININ_SIFRESI"
     }
   }
   ```

   **Kaydet.** Bu dosyanın ekran görüntüsü paylaşılmaz. Gönderen adı ("DiyetBütçem") ve 10 dakikalık sınır (20)
   `appsettings.json`'dan gelir; değiştirmek gerekmez.
4. **Veritabanı:** SSMS'te sunucudaki veritabanına (`ard126silbcomtr_diyetbutcem`) bağlan, onu seç ve
   `veritabani\03_eposta_dogrulama.sql`'i çalıştır. Sonuçtaki iki sütun da `1` olmalı.
5. **Yükle:** 4. bölümdeki komutlarla yeni `api.zip`'i hazırla, 8. bölümdeki gibi yükle.
6. **Dene:** emülatörde yalnızca `flutter run` (sunucuya bağlanır). Gerçek bir e-posta adresinle kayıt ol; kod birkaç
   saniyede gelmeli (gelmezse spam klasörüne bak). Kodu gir, **Profil** sekmesinde bütçeni kaydet.
   Eski hesabınla girersen doğrulama ekranında **Kod gönder**'e bas.

## 10. Besin veritabanı ve sevmediğin besinler

Bu sürüm sunucuda yeni bir ayar istemez. **Sıra:** önce veritabanı, sonra paket. Yeni API `Besin.Kaynak`
sütununu okur; script çalışmadan yüklenirse profil ve besin uçları 500 verir. Eski API yeni sütunu yok sayar,
bu yüzden scripti önce çalıştırmak güvenlidir.

1. **Veritabanı:** SSMS'te sunucudaki veritabanına (`ard126silbcomtr_diyetbutcem`) bağlan, onu seç ve
   `veritabani\04_besinler.sql`'i çalıştır. Sonuçta `Besin` 140, `FiyatliBesin` 123 görünmeli.
   Aynı scripti bilgisayardaki `DiyetButcemDb`'de de çalıştır (`Docs/Kurulum.md`, 9. bölüm).
2. **Yükle:** 4. bölümdeki komutlarla yeni `api.zip`'i hazırla, 8. bölümdeki gibi yükle. Bu sürümde paket
   değişmediği için yalnızca `DiyetButcemApi.dll` ve `DiyetButcemApi.pdb`'yi içeren küçük bir zip de yeter
   (4 Aralık'ta böyle yüklendi: 84 KB).
3. **Dene:** `https://api.ardayesilbas.com.tr/api/durum` açılmalı; `/api/besinler` girişsiz açılınca 401 vermeli
   (404 veriyorsa eski sürüm çalışıyor). Emülatörde `flutter run`, **Profil** sekmesinde **Sevmediğin besinler**:
   liste gelmeli, kaydedince profilde görünmeli.

Fiyatlar güncellenince yalnızca 1. adım tekrarlanır (`veritabani/kaynak/README.md`, "Fiyatları güncellemek");
API'yi yeniden yüklemek gerekmez.

## 11. Yapay zekâ anahtarı (Gemini, bir kez)

Diyet listesinin fotoğrafını okumak için Google'ın Gemini API'si kullanılır (18 Aralık 2026 sürümünden beri).
Anahtar yoksa API yine çalışır; yalnızca fotoğraftan okuma "şu an kapalı" der. Hangi modellerin sırayla
deneneceği ve günlük sınırlar (kişi başı 10, toplam 200) `appsettings.json`'daki `YapayZeka` bölümündedir.

1. **Anahtarı al:** <https://aistudio.google.com/apikey> adresinde Google hesabınla giriş yap. İlk girişte şartları
   kabul et (Google AI Studio 18 yaş ve üstü içindir; hesapta yaş doğrulanmış olmalı). **API anahtarı oluştur**
   (Create API key) → proje sorulursa varsayılan projeyi seç → anahtar görünür, **kopyala**. Kart bilgisi ya da
   faturalandırma gerekmez; ücretsiz katman kullanılır.
2. **Sunucuya koy:** Plesk'te `api.ardayesilbas.com.tr` → **Dosya Yöneticisi** → `appsettings.Production.json` →
   **Kod Düzenleyicide Düzenle**. `Eposta` bölümünün kapanış `}` işaretinin arkasına virgül koy ve altına yeni
   bölümü ekle; dosyanın son `}` işareti en sonda kalır:

   ```json
     "Eposta": {
       ...
       "Sifre": "..."
     },
     "YapayZeka": {
       "Anahtar": "KOPYALADIĞIN_ANAHTAR"
     }
   }
   ```

   **Kaydet.** Virgül ya da tırnak eksik kalırsa API ayarları okuyamaz; kaydettikten sonra
   `https://api.ardayesilbas.com.tr/api/durum` açılmalı ve uygulamada giriş yapılabilmeli.
3. **Bilgisayara koy:** aynı bölümü `api\appsettings.Local.json`'a da ekle (bilgisayarda fotoğraf okumayı
   denemek için). Bu dosya da git'e girmez.

Kurallar:

- Anahtar kimseyle paylaşılmaz; sohbete yazılmaz, ekran görüntüsünde görünmez, depoya girmez. Sızarsa AI Studio'daki
  anahtar listesinden silinir, yenisi oluşturulur ve iki dosyaya yazılır.
- Ücretsiz katmanda gönderilen içerik Google tarafından ürünlerini geliştirmek için kullanılabilir
  ([fiyatlandırma sayfası](https://ai.google.dev/gemini-api/docs/pricing)). Bu yüzden uygulama fotoğrafı göndermeden
  önce kullanıcıdan onay alacak ve listedeki adı soyadı kapatmasını isteyecek; fotoğraf sunucuda saklanmaz.
- Sınırlar anahtar başına değil proje başınadır; günlük sınır gece yarısı (ABD Pasifik saati) sıfırlanır.

## 12. Google ile giriş, listeler ve plan (18 Aralık 2026)

**Sıra:** önce veritabanı, sonra paket. Yeni API `GoogleId`, `Kesin` sütunlarını ve `ListeOkuma` tablosunu kullanır;
script çalışmadan yüklenirse giriş ve profil 500 verir. Eski API bu değişikliklerle sorunsuz çalışır.

1. **Veritabanı:** sunucudaki veritabanında `veritabani\05_google_liste_plan.sql`'i çalıştır; en altta `1 1 1 1`
   görünmeli (18 Aralık'ta çalıştırıldı).
2. **Paket:** 4. bölümdeki komutlarla paketi hazırla. Yeni NuGet paketi yok; yüklenecekler `DiyetButcemApi.dll`,
   `DiyetButcemApi.pdb` ve `appsettings.json` (Google istemci kimliği ve Gemini model listesi eklendi; gizli bilgi
   içermez). `appsettings.Production.json`'a dokunulmaz.
3. **Dene:** `/api/durum` açılmalı; `/api/listeler` ve `/api/planlar` girişsiz açılınca 401 vermeli (404 ise eski
   sürüm çalışıyor). Uygulamada Google ile giriş, fotoğraftan liste okuma ve plan oluşturma denenir
   (`Docs/Kurulum.md`, 10. bölüm).

18 Aralık'ta böyle yüklendi: yalnızca `DiyetButcemApi.dll`, `DiyetButcemApi.pdb` ve `appsettings.json`'ı içeren 154 KB'lık
bir zip. Yüklemeden sonra `/api/auth/google`'a geçersiz bir belge gönderildiğinde 401 döndü; bu, sunucunun Google'ın
anahtar listesine ulaşabildiğini gösterir (ulaşamasaydı 503 dönerdi).

Google Play'e yüklerken: Play, uygulamayı kendi anahtarıyla imzalar (Play App Signing). Play Console → **Test ve
yayınla → Uygulama bütünlüğü → Uygulama imzalama** sayfasındaki "Uygulama imzalama anahtarı sertifikası"nın SHA-1'i,
Google Cloud'da ayrı bir Android istemcisi olarak eklenmeli; yoksa Play'den indirilen uygulamada Google ile giriş
çalışmaz.

## 13. Hızlı okuma ve plan kuralları (19 Aralık 2026)

Bu sürüm veritabanı değişikliği ya da `appsettings.Production.json`'a yeni bir ayar istemez. Değişenler:

- **Okuma süresi:** fotoğraf önce Flash-Lite modeliyle okunur (2-8 sn); Flash 55 sn'de yanıt veremediği için ikinci
  sıraya alındı. Model kısa düşünür (`DusunmeDuzeyi: "low"`) ve yanıtı kısa bir JSON biçiminde yazar; modelin
  unuttuğu kapanış parantezleri API'de tamamlanır.
- **Yemekler:** "1 kase mercimek çorbası", "4 yemek kaşığı bulgur pilavı" gibi satırlar asıl besiniyle ve çiğ ya da
  kuru gramıyla eklenir (yaklaşık 40 g kırmızı mercimek, 35 g bulgur). Liste ekranı bunları uyarıda gösterir.
- **Plan:** sevmediğin, alerjen ya da kesin kaçındığın besin aynı türden bir besinle değişir (mercimek yerine nohut
  gibi). Bütçe için değişiklik yalnızca aynı türden besinler arasında yapılır (balık yerine balık, ekmek yerine
  ekmek); zeytinyağı, çeşniler, salata sebzeleri, avokado ve yumurta bütçe için değişmez; tam tahıl yalnızca tam
  tahılla değişir; tasarruf en az 5 TL ya da planın %1'i kadar değilse değişiklik yapılmaz. Miktarlar azaltılmaz.

1. **Paket:** `DiyetButcemApi.dll`, `DiyetButcemApi.pdb`, `appsettings.json` (model sırası; gizli bilgi içermez) ve
   `web.config` (`stdoutLogEnabled="false"`: sorun ararken açılan hata günlüğü kapatıldı). `appsettings.Production.json`'a
   dokunulmaz.
2. **Yükleme (19 Aralık'ta böyle yapıldı):** dört dosya `guncelleme.zip` olarak, `app_offline.htm` ile birlikte
   GitHub'da geçici bir dala kondu. Plesk'te **Yeni Ekle → URL ile dosya içe aktar** ile önce zip, sonra
   `app_offline.htm` indirildi (API durur). Zip **Eylemler → Dosyaları Çıkart** ile, **Varolan dosyaları değiştirin**
   işaretli açıldı; iki geçici dosya **Sil** ile Geri Dönüşüm Kutusuna taşındı ("kalıcı olarak kaldır" işaretlenmez)
   ve API yeni sürümle açıldı. Adres olarak `https://cdn.jsdelivr.net/gh/ArdaYesilbas/DiyetButcem@<dal>/<dosya>`
   kullanıldı; sunucu `raw.githubusercontent.com`'dan çok yavaş indiriyor. Çıkarmadan sonra `DiyetButcemApi.dll`'in
   tarihi değişmediyse dosya kilitliydi: zip'i bir kez daha çıkart. İş bitince geçici dal GitHub'dan silinir.
3. **Dene:** `/api/durum` 200 vermeli; `/api/auth/login`'e boş gövde 400 ("E-posta gerekli."), `/api/listeler` girişsiz
   401 vermeli. Uygulamada örnek listeyi fotoğraftan oku: yemek satırları "asıl besiniyle eklendi" uyarısında görünmeli
   (19 Aralık'ta "4 yemek kaşığı bulgur pilavı" → Bulgur 35 g, "1 kase mercimek çorbası" → Kırmızı mercimek 40 g geldi).

Bu sürüm, Claude'un çalışma alanında Arda'nın son `dotnet publish` çıktısındaki kütüphanelere karşı derlendi
(bağımlılıkların sürümleri birebir aynı). Bir sonraki yayın 4. bölümdeki gibi bilgisayardan yapılırsa her şey yine
pakette olur.

## Sık hatalar

| Ne oldu | Neden | Çözüm |
| --- | --- | --- |
| `appsettings.Production.json`'u düzenledikten sonra giriş yapılamıyor ya da 500 | Dosyada virgül, tırnak ya da süslü parantez eksik | Kod düzenleyicide 11. bölümdeki şekle göre düzelt, kaydet |
| Profil ya da besin uçları 500, günlükte `Invalid column name 'Kaynak'` | 04 scripti sunucu veritabanında çalışmamış | 10. bölüm 1. adım |
| Giriş ya da profil 500, günlükte `Invalid column name 'GoogleId'` ya da `'Kesin'` | 05 scripti sunucu veritabanında çalışmamış | 12. bölüm 1. adım |
| Play'den indirilen uygulamada Google ile giriş çalışmıyor | Play'in imza anahtarının SHA-1'i Google Cloud'da yok | 12. bölümün son paragrafı |
| Fotoğraftan okuma bir dakikadan uzun bekleyip "şu an ulaşılamıyor" diyor | Model uzun düşünüyor; okuma süre sınırını aşıyor (18 Aralık 2026'da yaşandı: istekler 75 sn'de 503 ile bitiyordu) | `appsettings.json`'da `YapayZeka:DusunmeDuzeyi` `"low"` olmalı. Plesk → Günlükler → Günlük Dosyalarını Yönet → IIS günlüğünü indir; `POST /api/listeler/oku` satırının sonundaki sayı isteğin milisaniye cinsinden süresidir |
| Okuma "(Ayrıntı: 503, 503, zaman aşımı)" diyor | Google'ın Gemini servisi o an yoğun. 503 kotayla ilgili değildir; Google'ın sunucuları isteği karşılayamıyor (19 Aralık 2026 03:00'te yaşandı; 5 dakika sonra okuma 15 sn'de bitti) | Birkaç dakika sonra yeniden dene ya da **Elle gir**. Uzun sürerse `YapayZeka:Modeller`'e başka bir model eklenebilir |
| **URL ile dosya içe aktar** "transfer speed was too slow" diyor | Sunucu `raw.githubusercontent.com`'dan çok yavaş indiriyor | Aynı dosyayı jsDelivr adresiyle iste: `https://cdn.jsdelivr.net/gh/<kullanıcı>/<depo>@<dal>/<dosya>` |
| Zip çıkarıldı ama `DiyetButcemApi.dll`'in tarihi değişmedi | API dosyayı tutuyordu | `app_offline.htm` yerindeyken zip'i bir kez daha çıkart |
| Fotoğraftan okuma hep "şu an ulaşılamıyor" | Gemini anahtarı geçersiz ya da modellerin adı değişmiş | Hata günlüğünde `Gemini` satırlarına bak: 400/403 anahtar, 404 model adı; `appsettings.json`'daki `YapayZeka:Modeller`'i güncelle |
| HTTP 500.30, "ASP.NET Core app failed to start" | `appsettings.Production.json` yok ya da hatalı, veritabanına bağlanılamıyor | Aşağıdaki "Hata günlüğü"nü aç, ilk hatayı oku |
| HTTP 500.35 ya da 500.34 | İki ASP.NET Core uygulaması aynı uygulama havuzunda | 2. bölüm 4. adım: atanmış uygulama havuzunu aç |
| HTTP 500.19 | `web.config` okunamadı | `web.config` bozulduysa paketi yeniden yükle; sürerse Turkticaret'e sor |
| `/api/durum` 404 veriyor | Dosyalar bir alt klasörde kaldı | `DiyetButcemApi.dll` ve `web.config` doğrudan belge kök dizininde olmalı |
| Uygulamada "Sunucuya ulaşılamadı" | Adres yanlış ya da SSL yok | Tarayıcıda `https://api.ardayesilbas.com.tr/api/durum` adresini aç |
| SSMS: "A network-related or instance-specific error" | Ağ 1433 portunu kapatıyor | Telefonun internet paylaşımıyla dene ya da Webadmin'i kullan |
| SSMS: "Login failed for user" | Kullanıcı adı ya da şifre yanlış | Plesk → Veritabanları → kullanıcı → şifreyi değiştir; `appsettings.Production.json`'u da güncelle |
| Let's Encrypt alınamıyor | Alan adı kaydı henüz yayılmadı ya da API zaten yüklü | Birkaç saat sonra dene; API yüklüyse `web.config`'i geçici olarak `web.config.bak` yap, sertifikayı al, adını geri değiştir |
| Plesk'te yüklemede "No upload response" | Plesk 30 dakika işlem yapılmayınca oturumu kapatır; yükleme kapanmış oturumla başlarsa yarıda kesilir (4 Aralık 2026'da yaşandı) | Sayfayı yenile, istenirse tekrar giriş yap ve yüklemeyi hemen başlat. Dosyayı seçememe gibi bir sorunda **+ → URL ile dosya içe aktar** ile Plesk dosyayı bir adresten kendisi de indirebilir |
| PUT/DELETE isteklerinde 405 | Sunucudaki WebDAV modülü | 3 Aralık 2026'da denendi: bu sunucuda PUT ve DELETE API'ye ulaşıyor (yanıtta `Allow: GET` vardı, WebDAV araya girmiyor). Yine de olursa `web.config`'e WebDAV'ı kaldıran satırlar eklenir (Claude'a yaz) |
| 500.30 ve günlükte `Eposta:Sunucu boş` | `appsettings.Production.json`'da `Eposta` bölümü yok | 9. bölüm 3. adım |
| Kod e-postası gelmiyor, uygulamada "Şu an e-posta gönderemiyoruz" | SMTP sunucu adı, port ya da şifre yanlış | Hata günlüğünde `Kod e-postası gönderilemedi` satırının altındaki hataya bak: `Authentication` geçiyorsa şifre ya da kullanıcı adı (tam adres olmalı; panelde **Düzenle → Şifre**'den yeni şifre verilebilir); `certificate`/`SSL` ya da zaman aşımı geçiyorsa sunucu `smtp.turkticaret.net`, port `465` mi bak |
| "Şu an çok fazla kod isteniyor" | 10 dakikada 20 e-posta sınırı doldu | Birkaç dakika bekle. Sınırı 25'in üstüne çıkarma: Turkticaret IP'yi 60 dakika engeller |
| Kod e-postası spam klasörüne düşüyor | Yeni adres, alıcının e-posta sağlayıcısı henüz tanımıyor | "Spam değil" olarak işaretle; alan adının SPF kaydı Turkticaret'e izin veriyor. Sürerse Turkticaret'e DKIM'i sor |

**Hata günlüğü:** `web.config`'i aç, `stdoutLogEnabled="false"` değerini `"true"` yap, kaydet; aynı yerde `logs`
klasörü oluştur. Adresi tarayıcıda yenile, `logs` içindeki `stdout_...log` dosyasını aç. Günlük oluşmuyorsa
**Barındırma** ayarlarında "Ek yazma ve değiştirme izinleri" kutusunu geçici olarak işaretle. Sorunu bulunca
`stdoutLogEnabled`'ı `"false"` yap ve izni geri kapat.
