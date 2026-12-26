# Kurulum: veritabanı, API, scaffold ve Flutter projesi

Bu rehber projeyi bilgisayarına alıp veritabanını kurmayı, API'yi çalıştırmayı, scaffold ile C# sınıflarını
üretmeyi, Flutter projesini oluşturmayı, kayıt/giriş akışını (7. bölüm) ve e-posta doğrulama, şifremi unuttum ve
profili (8. bölüm) denemeyi adım adım anlatır.

## Gerekenler

- .NET 10 SDK (`dotnet --version` 10 ile başlamalı)
- SQL Server (Express ya da Developer) ve SSMS
- Android Studio ve Flutter (uygulama adımlarında lazım olacak)

## 1. Depoyu bilgisayarına al

Android Studio karşılama ekranındaysan: **More Actions > Get from Version Control** (bazı sürümlerde
"Get from VCS"). Açık bir proje varsa: **File > New > Project from Version Control**.
URL `https://github.com/ArdaYesilbas/DiyetButcem`, klasör örneğin `C:\Projeler\DiyetButcem`, **Clone**.
"Git is not installed" uyarısı çıkarsa yanındaki **Download and Install** bağlantısına tıkla, sonra tekrar dene.

GitHub Desktop kullanıyorsan: **File > Clone repository > URL**.

## 2. Veritabanını kur (SSMS)

1. SSMS'i aç ve kendi SQL Server'ına bağlan. Bağlanırken **Server name** kutusunda yazanı not et
   (ör. `.`, `.\SQLEXPRESS`, `(localdb)\MSSQLLocalDB`); 3. ve 4. adımlarda lazım.
2. Object Explorer'da **Databases**'e sağ tıkla, **New Database...**, ad `DiyetButcemDb`, **OK**.
3. **File > Open > File...** ile `veritabani\01_tablolar.sql` dosyasını aç. Üstteki veritabanı listesinden
   `DiyetButcemDb`'yi seç ve **Execute** (F5). Alttaki mesajlarda hata olmamalı.
4. Aynısını `veritabani\02_temel_veri.sql` için yap.
5. Aynısını `veritabani\03_eposta_dogrulama.sql` için yap. Sonuçtaki iki sütun da `1` yazmalı.
6. Aynısını `veritabani\04_besinler.sql` için yap. Sonuçta en az 140 besin, 123 fiyatlı besin görünmeli.
7. Kontrol: `SELECT * FROM dbo.Alerjen;` 14 satır döndürmeli.

## 3. API'yi bir kez çalıştır

1. `api\appsettings.Local.ornek.json` dosyasını aynı klasöre `appsettings.Local.json` adıyla kopyala.
   Örnekte `Server=(localdb)\\MSSQLLocalDB` yazar; SSMS'e başka bir server adıyla bağlanıyorsan onu yaz.
   JSON'da ters eğik çizgi iki kez yazılır: `Server=.\\SQLEXPRESS`. Bu dosya git'e girmez.
2. Terminal aç (Android Studio'da alttaki **Terminal** sekmesi ya da PowerShell):

   ```
   cd C:\Projeler\DiyetButcem\api
   dotnet run
   ```

3. `Now listening on: http://0.0.0.0:5000` yazınca tarayıcıda `http://localhost:5000/api/durum` adresini aç.
   `{"durum":"çalışıyor", ...}` görmelisin. Durdurmak için terminalde Ctrl+C.

## 4. Scaffold: tablolardan C# sınıflarını üret

1. EF aracını kontrol et: `dotnet ef --version`.
   - Komut bulunamazsa: `dotnet tool install --global dotnet-ef`
   - Sürüm 10 ile başlamıyorsa: `dotnet tool update --global dotnet-ef`
2. `dotnet --list-runtimes` yaz. Listede `Microsoft.AspNetCore.App 10.` ile başlayan satır yoksa
   [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)'yı kur (Windows x64 Installer), sonra terminali
   kapatıp aç. Bilgisayarda yalnızca .NET 11 olsa bile proje .NET 10 olduğu için .NET 10 gerekir.
3. Paketleri indir (proje ilk kez açıldığında bir kez; `dotnet ef` bunu kendisi yapmaz):

   ```
   dotnet restore
   ```

4. `api` klasöründeyken şu komutu tek satır olarak çalıştır. `Server=.` kısmını kendi server adınla değiştir;
   komut satırında ters eğik çizgi tek yazılır (`Server=.\SQLEXPRESS`):

   ```
   dotnet ef dbcontext scaffold "Server=.;Database=DiyetButcemDb;Trusted_Connection=True;TrustServerCertificate=True" Microsoft.EntityFrameworkCore.SqlServer --output-dir Models --context-dir Data --context AppDbContext --no-onconfiguring --no-pluralize
   ```

   Bayraklar dersteki gibi: sınıflar `Models`'e, `AppDbContext` `Data`'ya gider, bağlantı dizesi koda gömülmez,
   adlar çoğullanmaz.
5. Sonuç: `api\Models\` içinde 13 dosya ve `api\Data\AppDbContext.cs`. `BesinAlerjen` ve `KullaniciAlerjen` ara
   tabloları ayrı sınıf olmaz; `AppDbContext` içinde çoktan çoğa ilişki olarak gelir (ör. `Besin.Alerjen` listesi).
   Bu dosyalar elle değiştirilmez.
6. `dotnet build` yaz: sonunda `0 Error(s)` görmelisin.

### Sık hatalar

| Hata mesajı | Neden | Çözüm |
| --- | --- | --- |
| NETSDK1004: project.assets.json bulunamadı / Unable to retrieve project metadata | Paketler henüz indirilmedi | `dotnet restore`, sonra komutu tekrarla |
| Framework 'Microsoft.NETCore.App' (ya da 'Microsoft.AspNetCore.App'), version '10.0.x' was not found | .NET 10 kurulu değil | .NET 10 SDK'yı kur, terminali kapatıp aç |
| A network-related or instance-specific error | Server adı yanlış ya da SQL Server çalışmıyor | SSMS'teki server adını aynen yaz |
| The certificate chain was issued by an authority that is not trusted | Bağlantı şifreli, yerel sertifika güvenilir değil | Bağlantı dizesinde `TrustServerCertificate=True` olsun |
| Cannot open database "DiyetButcemDb" | Veritabanı yok ya da adı farklı | 2. adımı kontrol et |
| Could not execute because the specified command or file was not found | `dotnet-ef` aracı kurulu değil | `dotnet tool install --global dotnet-ef` |
| Build failed | Proje derlenmiyor | `dotnet build` yaz, ilk hatayı Claude'a gönder |

## 5. Flutter projesini oluştur

Deponun ana klasöründe (ör. `C:\Projeler\DiyetButcem`) terminalde:

```
flutter create --org com.diyetbutcem --project-name diyetbutcem --platforms android mobil
```

`mobil` klasörü oluşur. İstersen `cd mobil` ve `flutter run` ile emülatörde örnek sayaç uygulamasının açıldığını gör.
Bu adım yalnızca Android dosyalarını üretmek için; uygulamanın kodunu (`mobil/lib/`) Claude yazacak.

## 6. Üretilen dosyaları GitHub'a gönder

Scaffold, build ya da flutter create hatayla bittiyse gönderme; hatayı Claude'a yaz.

**Android Studio:** **Git > Commit...** (Ctrl+K). Listede `api/Models`, `api/Data` ve `mobil` altındaki yeni dosyaları işaretle.
Mesaj kutusuna `Docs/SonrakiCommitMesaji.txt` dosyasının içeriğini yapıştır, **Commit and Push...**, sonra **Push**.

**GitHub Desktop:** Yeni dosyalar listelenir. **Summary**'ye mesajın ilk satırını, **Description**'a gerisini
yapıştır, **Commit to main**, sonra **Push origin**.

`appsettings.Local.json` listede görünmemeli (git'e girmez). Görünürse işaretleme.

## 7. Kayıt ve girişi dene

Önce Android Studio'da **Git > Pull** ile son kodu al.

### API

1. `appsettings.Local.json` olduğu gibi kalır; içinde yalnızca bağlantı dizesi olması yeterli. Geliştirme için JWT
   anahtarı `appsettings.Development.json`'da hazır. O anahtar yalnızca bilgisayarında çalışır, API sunucuda onunla
   başlamayı reddeder.
2. `api` klasöründe terminalde (yeni paketler geldiği için `dotnet restore` bu sefer bir kez gerekli):

   ```
   dotnet restore
   dotnet run
   ```

   `Now listening on: http://0.0.0.0:5000` yazmalı. Windows Güvenlik Duvarı izin isterse **Özel ağlar** için izin ver.
3. Tarayıcıda `http://localhost:5000/swagger` adresini aç. Her uçta **Try it out**, sonra **Execute**:
   - `POST /api/auth/kayit`: gövdeye ad soyad, e-posta ve en az 8 karakterlik şifre yaz. Sonuç **201** olmalı;
     yanıtta `accessToken` ve `refreshToken` görünür. Aynı e-postayla bir daha denersen **409**.
   - `POST /api/auth/login`: doğru şifreyle **200**, yanlış şifreyle **401**.
   - Sayfanın sağ üstündeki **Authorize** butonuna bas, `accessToken` değerini yapıştır (başına `Bearer` yazma),
     **Authorize**, **Close**. Sonra `GET /api/auth/me`: **200** ve kullanıcı bilgilerin.
4. SSMS'te `SELECT * FROM dbo.Kullanici;` ve `SELECT * FROM dbo.RefreshToken;` çalıştır. Şifre düz metin olarak
   değil, `SifreSalt` ve `SifreHash` sütunlarında ikili veri olarak durur; refresh token'ın kendisi değil SHA-256 özeti
   saklanır.
5. API'yi kapatma, uygulama ona bağlanacak.

### Uygulama

1. Android Studio'da yeni bir terminal sekmesi aç (Terminal penceresindeki **+**):

   ```
   cd mobil
   flutter pub get
   ```

2. Emülatörü başlat (**Device Manager**, telefonun yanındaki ▶; panel darsa ▶ sağda gizli kalır, paneli genişlet ya
   da başlığındaki **⋮ > Resize > Maximize Tool Window**). Ana ekran gelince bilgisayardaki API'ye bağlanmak için:

   ```
   flutter run --dart-define=API_TABAN=http://10.0.2.2:5000
   ```

   Yalnızca `flutter run` yazılırsa uygulama sunucudaki API'ye (`https://api.ardayesilbas.com.tr`) bağlanır; bu
   bölümdeki denemeler bilgisayardaki API içindir.
3. Giriş ekranında **Hesabın yok mu? Kayıt ol**, formu doldur, **Kayıt ol**. Ana ekran açılmalı ve
   "Merhaba ..." yazmalı.
4. Uygulamayı kapatıp yeniden aç: doğrudan ana ekran gelmeli (oturum telefonda şifreli saklandı).
5. **Profil** sekmesinde **Çıkış yap**. Giriş ekranında önce yanlış şifre dene ("E-posta ya da şifre hatalı."),
   sonra doğru şifreyle gir.
6. API terminalinde Ctrl+C ile API'yi durdur, uygulamada giriş yapmayı dene: "Sunucuya ulaşılamadı..." çıkmalı.
7. `mobil` klasöründe `flutter test` yaz: sonunda `All tests passed!` görmelisin.

Emülatörde önceki sayaç uygulaması (adı `diyetbutcem`) duruyorsa silebilirsin. Uygulamanın kimliği
`com.diyetbutcem.app` oldu; eskisiyle ayrı uygulama olarak görünür.

### Sık hatalar

| Ne oldu | Neden | Çözüm |
| --- | --- | --- |
| Uygulamada "Sunucuya ulaşılamadı" | Mesajdaki adrese bak: `10.0.2.2` ise bilgisayardaki API çalışmıyor; sunucu adresiyse emülatörün interneti yok (uçak modu açık kalmış olabilir) | API terminalinde `Now listening` yazıyor mu bak; `10.0.2.2` yalnızca emülatörde çalışır |
| `flutter run`: "No supported devices connected" | Emülatör açık değil | Önce emülatörü başlat, ana ekranı bekle, sonra `flutter run` |
| API açılırken `ConnectionStrings:Varsayilan boş` | `appsettings.Local.json` yok | 3. bölüm 1. adım |
| API açılırken `Jwt:Anahtar en az 32 karakter olmalı` | API Development ortamında başlamadı | `api` klasöründe `dotnet run` ile başlat |
| Kayıtta `Yetki tablosunda 'Uye' satırı yok` | `02_temel_veri.sql` çalışmamış | 2. bölüm 4. adım |
| "Çok fazla deneme yaptın" (429) | Bir dakikada 10'dan fazla kayıt ya da giriş | Bir dakika bekle; şifre deneme saldırılarına karşı sınır |
| `flutter pub get` uzun sürüyor | İnternet yavaş | Bekle; "Waiting for another flutter command" yazarsa Android Studio'yu kapatıp yeniden dene |
| Derlemede `minSdkVersion` hatası | Eski Gradle önbelleği | `flutter clean`, sonra `flutter pub get` ve tekrar çalıştır |

### pubspec.lock

`flutter pub get`, `mobil/pubspec.lock` dosyasına yeni paketlerin tam sürümlerini yazar. Bu dosyayı Claude, izin
verilen proje klasöründen alıp commit'ledi (3 Aralık 2026). Bir sonraki Pull'dan önce bilgisayardaki aynı dosyanın
yerel değişikliğini geri al: `git checkout -- mobil/pubspec.lock` (ayrıntı: `Docs/CalismaDuzeni.md`).

## 8. E-posta doğrulama, şifremi unuttum ve profili dene

Önce Android Studio'da **Git > Pull** ile son kodu al.

### Veritabanı

SSMS'te bilgisayardaki `DiyetButcemDb` seçiliyken `veritabani\03_eposta_dogrulama.sql` dosyasını aç ve çalıştır
(F5). Sonuçtaki iki sütun da `1` yazmalı. Script ikinci kez çalışırsa bir şey bozulmaz, var olanı atlar.

Bu script `Kullanici` tablosuna `EpostaDogrulandi` sütununu, bir de `DogrulamaKodu` tablosunu ekler. Daha önce açılmış
hesaplar "doğrulanmamış" başlar; uygulama onlardan da bir kez kod ister. Scaffold'u yeniden çalıştırmak gerekmiyor:
`Models/DogrulamaKodu.cs` ve `AppDbContext`'teki eklemeler scaffold'un üreteceğiyle aynı yazıldı.

### API

`api` klasöründe (kod e-postaları için MailKit paketi eklendiği için önce `dotnet restore`):

```
dotnet restore
dotnet run
```

**Bilgisayarda e-posta gönderilmez.** `appsettings.Local.json`'da `Eposta` bölümü olmadığı için kodlar API'nin
penceresine sarı bir uyarı olarak yazılır, kodu oradan okursun. Böylece denemeler hostingin gönderim sınırını
harcamaz:

```
warn: DiyetButcemApi.Services.KonsolEpostaGonderici[0]
      [GELİŞTİRME] E-posta gönderilmedi (Eposta ayarı yok). Alıcı: arda@ornek.com | Konu: DiyetBütçem doğrulama kodun: 482913
```

Bilgisayardan gerçek e-posta göndermeyi denemek istersen `appsettings.Local.json`'a sunucudakiyle aynı `Eposta`
bölümünü ekle (biçimi `api/appsettings.Production.ornek.json`'da). Bu gönderimler de Turkticaret'in 10 dakikalık sınırına sayılır.

### Uygulama

1. Emülatörü başlat, `mobil` klasöründe bilgisayardaki API'ye bağlanarak çalıştır:

   ```
   flutter run --dart-define=API_TABAN=http://10.0.2.2:5000
   ```

2. **Kayıt ol**. "E-postanı doğrula" ekranı açılır; **Kodu tekrar gönder** 60 saniye geri sayar.
3. Önce yanlış bir kod yaz: "Kod hatalı. 4 deneme hakkın kaldı." Sonra API penceresindeki kodu yaz, **Doğrula**.
   Ana ekran açılır ve altta "E-postan doğrulandı. Hoş geldin, ...!" görünür.
4. **Profil** sekmesi: **Bütçe ve dönem**'e dokun, **Haftalık** ya da **Aylık** seç, bütçe yaz (`1500`, `1.500` ya
   da `1.500,50` olur), **Kaydet**. Profilde "Haftalık 1.500 ₺" gibi görünmeli.
5. **Alerjiler**: açık rıza kutusu işaretlenmeden alerjen seçilemez. Kutuyu işaretle, ör. Süt ve Gluten'i seç,
   **Kaydet (2)**. Sonra tekrar aç, rızayı kaldır ve kaydet: alerjiler silinmeli.
6. **Çıkış yap**. Giriş ekranında **Şifremi unuttum**, e-postanı yaz, **Kod gönder**. API penceresindeki
   "şifre sıfırlama kodun" satırından kodu al, yeni şifreyi iki kez yaz, **Şifremi değiştir**. Ana ekran açılır;
   artık eski şifreyle giriş olmaz.
7. 03 scriptinden önce açılmış bir hesapla giriş yap: doğrulama ekranı açılır ama kod kendiliğinden gitmez,
   **Kod gönder**'e bas.
8. `mobil` klasöründe:

   ```
   flutter analyze
   flutter test
   ```

   `No issues found!` ve `All tests passed!` görmelisin. Bir şey çıkarsa çıktıyı olduğu gibi Claude'a yapıştır.

SSMS'te bakmak için: `SELECT KullaniciId, Amac, DenemeSayisi, OlusturmaTarihi, BitisTarihi, KullanimTarihi FROM
dbo.DogrulamaKodu;`. Kodun kendisi hiçbir yerde yok, yalnızca `KodHash` sütununda özeti duruyor.

### Kurallar

- Kod 15 dakika geçerli, bir kez kullanılır. Yeni kod istenince yalnızca en son kod geçerlidir.
- Bir koda en fazla 5 tahmin. Sonra yeni kod istemek gerekir.
- Aynı hesaba 60 saniyede bir ve 24 saatte en fazla 5 kod gider.
- Sunucunun tamamı 10 dakikada en fazla 20 e-posta gönderir (Turkticaret'in sınırı 10 dakikada 25-50).
- "Şifremi unuttum" e-postanın kayıtlı olup olmadığını söylemez; her durumda "kod gönderdik" der.
- Profil uçları (`/api/profil`) yalnızca e-postası doğrulanmış hesaplara açık; diğerleri 403 alır.

### Sık hatalar

| Ne oldu | Neden | Çözüm |
| --- | --- | --- |
| Bilgisayarda denerken e-postaya kod gelmedi | Bilgisayarda e-posta gönderilmez | Kodu `dotnet run` penceresindeki `[GELİŞTİRME]` satırından oku |
| API'de `Invalid column name 'EpostaDogrulandi'` | 03 scripti bu veritabanında çalışmamış | Bu bölümün "Veritabanı" adımı |
| `dotnet run`: `MailKit` bulunamadı | Paketler inmemiş | `dotnet restore`, sonra `dotnet run` |
| "Yeni kod istemek için biraz bekle." | 60 saniye dolmadı | Butondaki geri sayımı bekle |
| "Bugün için kod isteme hakkın doldu." | Aynı hesaba 24 saatte 5 kod gitti | Bilgisayarda deniyorsan SSMS'te `DELETE FROM dbo.DogrulamaKodu;` ile sıfırla (sunucuda yapma) |
| Profilde "Bu işlem için yetkin yok." | Hesabın e-postası doğrulanmamış | Çıkış yapıp tekrar gir, doğrulama ekranında kodu gir |

## 9. Besinleri ve "sevmediğin besinler"i dene

Önce Android Studio'da **Git > Pull** ile son kodu al.

### Veritabanı

SSMS'te bilgisayardaki `DiyetButcemDb` seçiliyken `veritabani\04_besinler.sql` dosyasını aç ve çalıştır (F5).
Sonuçta `Besin` 140, `FiyatliBesin` 123, `Olcu` 194, `AlerjenBagi` 50 görünmeli. Script tekrar çalışırsa bir şey
bozulmaz: besinleri ada göre günceller, kullanıcıların seçimlerine dokunmaz.

Bu script `Besin` tablosuna `Kaynak` sütununu ve "Şeker ve tatlılar" grubunu ekler, sonra 140 besini ev ölçüleri,
alerjenleri ve fiyatlarıyla yazar. Değerlerin ve fiyatların nereden geldiği: `veritabani/kaynak/README.md`;
besinlerin tamamını Excel'de görmek için `veritabani/kaynak/besinler.csv`. Scaffold'u yeniden çalıştırmak
gerekmiyor: `Models/Besin.cs`'e eklenen `Kaynak` özelliği scaffold'un üreteceğiyle aynı.

### API ve uygulama

1. `api` klasöründe `dotnet run`.
2. `mobil` klasöründe `flutter run --dart-define=API_TABAN=http://10.0.2.2:5000`.
3. **Profil** sekmesinde **Sevmediğin besinler**'e dokun. Besin listesi gelir; üstteki gruplarla süz
   (ör. **Sebze**), ya da arama kutusuna yaz. Arama Türkçe harf farkı gözetmez: `cilek` Çilek'i, `sut` Süt'ü bulur.
4. Birkaç besin işaretle; seçtiklerin üstte çip olarak görünür, çipteki çarpıyla çıkarılır. **Kaydet (3)**.
   Profilde "Brokoli, Ciğer..." gibi seçtiklerin listelenmeli.
5. **Veri kaynakları**'na dokun: TürKomp, USDA ve marketfiyati.org.tr yazmalı.
6. `mobil` klasöründe `flutter analyze` ve `flutter test`: `No issues found!` ve `All tests passed!`.

İstersen `api/DiyetButcemApi.http` dosyasındaki besin isteklerini de dene (`/api/besinler?ara=sut`).

### Sık hatalar

| Ne oldu | Neden | Çözüm |
| --- | --- | --- |
| API'de `Invalid column name 'Kaynak'` | 04 scripti bu veritabanında çalışmamış | Bu bölümün "Veritabanı" adımı |
| Sevmediğin besinler ekranında liste boş | Besinler yüklenmemiş | 04 scriptini çalıştır |
| SSMS'te `Besin grubu veritabanında yok` hatası | 02 scripti çalışmamış ya da yanlış veritabanı seçili | Üstteki listeden `DiyetButcemDb`'yi seç |

## 10. Google ile giriş, listeler ve planı dene

Önce Android Studio'da **Git > Pull** ile son kodu al.

### Veritabanı

SSMS'te `DiyetButcemDb` seçiliyken `veritabani\05_google_liste_plan.sql`'i çalıştır (F5). En alttaki kontrol
satırı `1 1 1 1` göstermeli. Script şunları ekler: `Kullanici.GoogleId` (şifre sütunları artık boş olabilir; her
hesapta şifre ya da Google'dan en az biri bulunur), `KullaniciSevmedigi.Kesin` ve fotoğraf okuma sınırı için
`ListeOkuma` tablosu. Tekrar çalıştırmak güvenlidir.

### Google Cloud (bir kez, 18 Aralık 2026'da yapıldı)

Google ile giriş için Google Cloud'da **DiyetButcem** projesi var (<https://console.cloud.google.com/auth/overview>):

- **Branding:** uygulama adı DiyetBütçem, kullanıcı türü External.
- **Clients:** *Web application* türünde **DiyetBütçem API**. Kimliği `api/appsettings.json`'da
  (`Google:IstemciKimligi`) ve `mobil/lib/sabitler.dart`'ta (`googleWebIstemciKimligi`) yazılı. Gizli değildir;
  "Client secret" hiç kullanılmaz ve hiçbir yere yazılmaz.
- **Clients:** *Android* türünde paket adı `com.diyetbutcem.app` ve bilgisayarın debug imza anahtarının SHA-1'i.
  Uygulama başka bir bilgisayarda derlenirse o bilgisayarın SHA-1'i de ayrı bir Android istemcisi olarak eklenir:

  ```powershell
  & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
  ```

- **Audience:** uygulama "Testing" durumunda; yalnızca **Test users** listesindeki Gmail hesapları Google ile
  girebilir (en fazla 100). Hocanın ya da test edenlerin Gmail'i buraya eklenir. E-posta ve şifreyle giriş herkese
  açıktır.

### API ve uygulama

1. `api` klasöründe `dotnet run`. Fotoğraftan okuma için `appsettings.Local.json`'da `YapayZeka:Anahtar` olmalı
   (anahtar Google AI Studio'dan alınır).
2. Android Studio'da üstte çıkan **Pub get**'e bas (ya da `mobil` klasöründe `flutter pub get`): yeni paketler
   `google_sign_in`, `image_picker` ve `google_mlkit_text_recognition`. Yeni Android paketleri eklendiği için
   çalışan uygulamayı **■ Stop** ile durdurup baştan derle; yeniden başlatmak (hot restart) yetmez. Sonra
   `flutter run --dart-define=API_TABAN=http://10.0.2.2:5000`.
3. **Google ile giriş:** giriş ekranında **Google ile devam et** → hesabını seç. Emülatörde Ayarlar → Hesaplar'dan
   bir Google hesabı açık olmalı (Play Store'lu emülatör). Aynı e-postayla şifreli bir hesabın varsa Google hesabı
   ona bağlanır; yoksa yeni hesap açılır ve e-posta kodu istenmez.
4. **Profil → Sevmediğin besinler:** üstteki çiplerden birine dokun; yanında 🚫 çıkar ("kesin"). Kesin besinler
   alerji gibi hiçbir planda yer almaz.
5. **Listelerim → Liste ekle → Galeriden seç:** bilgisayardaki bir liste fotoğrafını emülatör penceresine sürükleyip
   bırakırsan galeriye gider. Fotoğraf önce telefonda okunur; listeye benzemiyorsa "Yine de gönder" diye sorulur.
   Onay penceresinde **Onaylıyorum**; yarım dakika kadar sonra okunan liste açılır.
   Kırmızı kalemlere dokunup besini ve miktarı düzelt, **Listeyi kaydet**. **Elle gir** ile kalemleri tek tek de
   ekleyebilirsin; her öğünün yanındaki ⊕ yeni kalem açar.
6. **Planım → Plan oluştur:** listeyi, süreyi (1 hafta / 1 ay) ve başlangıç gününü seç. Profilde bütçe girilmiş
   olmalı. Plan açılınca üstte tahmini maliyet ve bütçe, altta günler görünür; değişen besinlerin yanında ⇄ ve
   nedeni ("Bütçe için değişti: Somon yerine") yazar.
7. `mobil` klasöründe `flutter analyze` ve `flutter test`: `No issues found!` ve `All tests passed!`.

### Sık hatalar

| Ne oldu | Neden | Çözüm |
| --- | --- | --- |
| "Google ile giriş ayarlarında bir sorun var" | Bu bilgisayarın SHA-1'i ya da paket adı Google Cloud'daki Android istemcisinde yok | "Google Cloud" başlığındaki komutla SHA-1'i al, Clients'a Android istemcisi olarak ekle; birkaç dakika sonra dene |
| "Google hesap seçimi açılamadı" | Telefonda/emülatörde Google hesabı yok | Ayarlar → Hesaplar → Google hesabı ekle |
| Hesap seçildikten sonra hata, ya da hiç hesap gösterilmiyor | Gmail, Audience'taki test kullanıcıları arasında değil | Audience → Test users → Add users |
| "Google ile giriş şu an kapalı" (503) | `appsettings.json`'da `Google:IstemciKimligi` boş | Depodaki `appsettings.json`'u kullan |
| "Fotoğraftan okuma şu an kapalı" (503) | `YapayZeka:Anahtar` yok | `appsettings.Local.json`'a anahtarı ekle |
| "Bugünlük fotoğraf okuma hakkın doldu" (429) | Kişi başı günde 10 liste okunur (liste çıkmayanlar sayılmaz); liste çıkmayanlar dahil en fazla 30 deneme | Listeyi elle gir ya da ertesi gün dene |
| Eski ekran açılıyor, Google düğmesi yok | Uygulama yeni paketlerle baştan derlenmemiş | **■ Stop**, sonra `flutter run`; olmazsa `flutter clean` ve yeniden `flutter run` |
| Plan oluştururken "önce bütçeni gir" | Profilde bütçe yok | Profil → bütçeyi gir |
| `Invalid column name 'GoogleId'` ya da `'Kesin'` | 05 scripti bu veritabanında çalışmamış | Bu bölümün "Veritabanı" adımı |


## 11. Alışveriş listesi, plandaki besini değiştirme ve hesap silmeyi dene

Önce Android Studio'da **Git > Pull** ile son kodu al.

### Veritabanı

SSMS'te `DiyetButcemDb` seçiliyken `veritabani\06_hesap_silme.sql`'i çalıştır (F5). En alttaki kontrol satırı `1`
göstermeli. Script, e-posta kodlarının amaçlarına "HesapSilme"yi ekler (web'deki hesap silme sayfası bu kodla
çalışır). Tablolar değişmez, scaffold gerekmez; tekrar çalıştırmak güvenlidir. Aynı script hostingdeki veritabanında
da çalıştırılmalı, yoksa web'den hesap silme kodu gönderilemez.

### API ve uygulama

1. `api` klasöründe `dotnet run`. Tarayıcıda `http://localhost:5000/gizlilik` ve `http://localhost:5000/hesap-silme`
   açılmalı. İletişim adresi `appsettings.json`'daki `Sayfalar:IletisimEpostasi`'ndan gelir.
2. Android Studio'da üstte çıkan **Pub get**'e bas (ya da `mobil` klasöründe `flutter pub get`): yeni paketler
   `url_launcher` (gizlilik politikasını tarayıcıda açar) ve `shared_preferences` (alışveriş listesindeki "aldım"
   işaretleri). Yeni Android paketleri eklendiği için çalışan uygulamayı **■ Stop** ile durdurup baştan derle;
   hot restart yetmez. Sonra `flutter run --dart-define=API_TABAN=http://10.0.2.2:5000`.
3. **Planım:** bir besine dokun; altta "… yerine ne gelsin?" açılır. Plan listedeki besini değiştirmişse ilk
   seçenek listedeki besindir. **Bütün günlerde değiştir** açıksa o satır planın her gününde değişir; **sevmediklerime
   eklensin** işaretlenirse eski besin sonraki planlarda gelmez. Seçince plan ve tahmini maliyet güncellenir.
4. **Alışveriş:** Planım'da açık olan planın listesi gelir. Besinler market sırasıyla (önce sebze ve meyve)
   gruplanır; miktar adet, kg ya da L olarak yukarı yuvarlanır ve yanında tahmini fiyatı yazar. Aldığını işaretle;
   işaretler telefonda kalır. 30 günlük planda üstteki çiplerle hafta hafta alışveriş listesi alınır.
5. **Profil:** en altta **Gizlilik politikası** (tarayıcıda açılır) ve **Hesabımı sil**. Silmeyi bir deneme hesabıyla
   dene: kutuyu işaretlemeden düğme açılmaz; silince giriş ekranına dönülür ve hesapla girilemez.
6. `mobil` klasöründe `flutter analyze` ve `flutter test`: `No issues found!` ve `All tests passed!`.

### Sık hatalar

| Ne oldu | Neden | Çözüm |
| --- | --- | --- |
| Web'den hesap silmede "Sunucuda bir sorun oluştu" | 06 scripti o veritabanında çalışmamış (`CK_DogrulamaKodu_Amac`) | Bu bölümün "Veritabanı" adımı |
| `MissingPluginException` (url_launcher ya da shared_preferences) | Uygulama yeni paketlerle baştan derlenmemiş | **■ Stop**, sonra `flutter run` |
| Gizlilik politikası açılmıyor, altta adres yazıyor | Telefonda/emülatörde tarayıcı yok | Adresi bilgisayarın tarayıcısında aç |
| Alışveriş sekmesi "Önce Planım sekmesinden bir plan oluştur" diyor | Hiç plan yok | Planım → Plan oluştur |
