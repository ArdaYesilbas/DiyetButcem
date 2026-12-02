# Yayın: API'yi sunucuya yükleme

Bu rehber .NET 10 API'yi Turkticaret'teki Windows Plesk hosting'e yüklemeyi anlatır. 1, 2, 3 ve 6. bölümler bir
kez yapılır. Kod değiştikçe yalnızca 4. ve 8. bölümler tekrarlanır.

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

1. **Connect > Database Engine**. **Server name:** `31.186.11.11`.
2. **Authentication:** **SQL Server Authentication**; **Login** ve **Password**: veritabanı kullanıcın.
3. **Encryption** "Mandatory" ise **Trust server certificate** kutusunu işaretle, **Connect**. Listede başka
   müşterilerin veritabanları da görünebilir; yalnızca kendininkini açabilirsin.
4. `veritabani\01_tablolar.sql` dosyasını aç, üstteki listeden `ard126silbcomtr_diyetbutcem`'i seç, **Execute**.
   Aynısını `02_temel_veri.sql` için yap.
5. Kontrol: `SELECT COUNT(*) FROM dbo.Alerjen;` 14 döndürmeli.

SSMS bağlanamazsa (bazı ağlar 1433 portunu kapatır) telefonun internet paylaşımıyla dene. Plesk'te
**Veritabanları** sayfasında veritabanının yanında **Webadmin** bağlantısı varsa scriptler tarayıcıdan da çalıştırılabilir.

## 2. api alt alan adını aç (bir kez)

1. **Web Siteleri ve Alan Adları** sayfasının üstündeki **Alt Alan Adı Ekle** butonuna bas (görünmüyorsa
   **Alan Adı Ekle**'nin yanındaki menüde).
2. **Alt alan adı:** `api`, ana alan adı `ardayesilbas.com.tr`. **Belge kök dizini** önerildiği gibi
   `api.ardayesilbas.com.tr` kalsın. **Tamam**.
3. Ana alan adının (`ardayesilbas.com.tr`) **Barındırma ve DNS** sekmesinde **Her web sitesi için atanmış IIS
   uygulama havuzu**'na gir ve aç. Her ASP.NET Core uygulaması kendi uygulama havuzunda çalışmalı.
4. Tarayıcıda `http://api.ardayesilbas.com.tr` adresini aç. Plesk'in varsayılan sayfası görünmeli. "Siteye ulaşılamıyor"
   çıkarsa alan adı kaydı henüz yayılmamıştır; birkaç saat bekle. Düzelmezse Turkticaret'ten
   "`api.ardayesilbas.com.tr` için `31.186.11.162` adresine A kaydı" iste.

## 3. SSL sertifikası (bir kez, API'yi yüklemeden önce)

Let's Encrypt doğrulama için sitenin içinden bir dosya okur. API yüklendikten sonra bütün istekleri API karşıladığı
için doğrulama takılabilir; bu yüzden sertifikayı önce al.

1. `api.ardayesilbas.com.tr` satırını aç → **Pano** → **SSL/TLS sertifikaları** → Let's Encrypt ile ücretsiz
   sertifika (buton "Ücretsiz Al" ya da "Yükle" diye geçebilir). E-postanı yaz, onayla.
2. Aynısını `ardayesilbas.com.tr` için de yap (`www` dahil). Play Store'un istediği gizlilik politikası sayfası orada
   duracak.
3. `api.ardayesilbas.com.tr` → **Barındırma ve DNS** → **Barındırma**: "HTTP'den HTTPS'ye kalıcı, SEO uyumlu 301
   yönlendirme" kutusunu işaretle, kaydet.
4. `https://api.ardayesilbas.com.tr` kilit simgesiyle açılmalı.

## 4. Yayın paketini hazırla (bilgisayarda, her güncellemede)

Android Studio'da **Git > Pull**, sonra deponun ana klasöründe terminalde:

```
cd api
dotnet publish -c Release -o ..\yayin\api
cd ..
Compress-Archive -Path yayin\api\* -DestinationPath yayin\api.zip -Force
```

- `yayin` klasörü git'e girmez. Paket 15–20 MB civarıdır (sunucuda .NET 10 kurulu olduğu için .NET'in kendisi
  pakete girmez).
- `appsettings.Local.json`, `appsettings.Development.json` ve örnek dosyalar pakete girmez (`DiyetButcemApi.csproj`).
- Bilgisayarında `appsettings.Production.json` oluşturma; o dosya yalnızca sunucuda durur.

## 5. Dosyaları yükle (ilk kez)

1. Plesk → `api.ardayesilbas.com.tr` → **Dosyalar**. Dosya yöneticisinde `api.ardayesilbas.com.tr` klasörüne gir.
2. İçinde Plesk'in koyduğu varsayılan dosyalar varsa (ör. `index.html`, `css`, `img`) işaretleyip sil.
   `.well-known` klasörü varsa (SSL için) dokunma.
3. **Karşıya Yükle** (ya da **+**) → `yayin\api.zip`. Yüklemenin bitmesini bekle.
4. `api.zip`'i işaretle → **Arşivden Çıkar** → "Mevcut dosyaların üzerine yaz" işaretli → **Tamam**.
5. `DiyetButcemApi.dll`, `web.config` ve `appsettings.json` doğrudan bu klasörde olmalı (bir alt klasörde değil).
   `api.zip`'i sil.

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
3. Dosyayı düzenlemek için aç, `api\appsettings.Production.ornek.json` dosyasının içeriğini yapıştır.
   `VERITABANI_KULLANICI_ADI`, `VERITABANI_SIFRESI` ve `BURAYA_YENI_RASTGELE_ANAHTAR` yerine kendi değerlerini yaz,
   **Kaydet**. Şifrede `\` varsa JSON'da `\\` olarak yazılır.
4. API'yi yeniden başlat: **Barındırma ve DNS** → **Her web sitesi için atanmış IIS uygulama havuzu** sayfasında
   **Geri Dönüştür** (Recycle). Bu buton yoksa `web.config` dosyasının sonuna boş bir satır ekleyip kaydet.
5. Kullanıcı adını, şifreyi ve JWT anahtarını bilgisayarındaki güvenli notta da sakla. Bu dosya depoda yok, git'e
   girmez.

## 7. Dene

1. Tarayıcıda `https://api.ardayesilbas.com.tr/api/durum`: `{"durum":"çalışıyor", ...}` görünmeli.
2. PowerShell'de kayıt (Swagger sunucuda kapalı, yalnızca bilgisayarda açılır):

   ```
   Invoke-RestMethod -Method Post -Uri https://api.ardayesilbas.com.tr/api/auth/kayit -ContentType "application/json" -Body '{"adSoyad":"Sunucu Deneme","email":"sunucu@ornek.com","sifre":"Deneme123"}'
   ```

   Yanıtta `accessToken` ve `refreshToken` olmalı.
3. SSMS'te sunucudaki veritabanında `SELECT * FROM dbo.Kullanici;`: yeni kullanıcı görünmeli.
4. Uygulamayı sunucuya bağla: `mobil` klasöründe

   ```
   flutter run --dart-define=API_TABAN=https://api.ardayesilbas.com.tr
   ```

   Kayıt ol ve giriş yap. Yayın (release) derlemesi bu adresi kendiliğinden kullanır.

## 8. Güncelleme (kod değişince)

1. 4. bölümdeki komutlarla yeni `api.zip` hazırla.
2. Veritabanında yeni tablo ya da sütun varsa önce o SQL scriptini SSMS'te sunucudaki veritabanında çalıştır.
3. Dosya yöneticisinde `api.ardayesilbas.com.tr` klasöründe **Dosya Oluştur** → `app_offline.htm`, içine
   `Bakım yapılıyor, birazdan döneceğiz.` yaz, kaydet. API durur ve dosyalarını serbest bırakır.
4. `api.zip`'i yükle, **Arşivden Çıkar** (üzerine yaz), zip'i sil.
5. `app_offline.htm`'yi sil; API yeni sürümle açılır. `appsettings.Production.json` pakette olmadığı için yerinde kalır.

## Sık hatalar

| Ne oldu | Neden | Çözüm |
| --- | --- | --- |
| HTTP 500.30, "ASP.NET Core app failed to start" | `appsettings.Production.json` yok ya da hatalı, veritabanına bağlanılamıyor | Aşağıdaki "Hata günlüğü"nü aç, ilk hatayı oku |
| HTTP 500.35 ya da 500.34 | İki ASP.NET Core uygulaması aynı uygulama havuzunda | 2. bölüm 3. adım: atanmış uygulama havuzunu aç |
| HTTP 500.19 | `web.config` okunamadı | `web.config` bozulduysa paketi yeniden yükle; sürerse Turkticaret'e sor |
| `/api/durum` 404 veriyor | Dosyalar bir alt klasörde kaldı | `DiyetButcemApi.dll` ve `web.config` doğrudan belge kök dizininde olmalı |
| Uygulamada "Sunucuya ulaşılamadı" | Adres yanlış ya da SSL yok | Tarayıcıda `https://api.ardayesilbas.com.tr/api/durum` adresini aç |
| SSMS: "A network-related or instance-specific error" | Ağ 1433 portunu kapatıyor | Telefonun internet paylaşımıyla dene ya da Webadmin'i kullan |
| SSMS: "Login failed for user" | Kullanıcı adı ya da şifre yanlış | Plesk → Veritabanları → kullanıcı → şifreyi değiştir; `appsettings.Production.json`'u da güncelle |
| Let's Encrypt alınamıyor | Alan adı kaydı henüz yayılmadı ya da API zaten yüklü | Birkaç saat sonra dene; API yüklüyse `web.config`'i geçici olarak `web.config.bak` yap, sertifikayı al, adını geri değiştir |
| PUT/DELETE isteklerinde 405 | Sunucudaki WebDAV modülü | `web.config`'e WebDAV'ı kaldıran satırlar eklenir (Claude'a yaz) |

**Hata günlüğü:** `web.config`'i aç, `stdoutLogEnabled="false"` değerini `"true"` yap, kaydet; aynı yerde `logs`
klasörü oluştur. Adresi tarayıcıda yenile, `logs` içindeki `stdout_...log` dosyasını aç. Günlük oluşmuyorsa
**Barındırma** ayarlarında "Ek yazma ve değiştirme izinleri" kutusunu geçici olarak işaretle. Sorunu bulunca
`stdoutLogEnabled`'ı `"false"` yap ve izni geri kapat.
