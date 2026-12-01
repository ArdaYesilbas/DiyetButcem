# Çalışma düzeni

Bu belge, projede kimin neyi nasıl yaptığını ve Git işlerinin nasıl yürüdüğünü anlatır.

## Kim ne yapar

- **Claude:** API kodunu, Flutter kodunu, SQL scriptlerini ve belgeleri yazar; kendi çalışma alanında commit atıp GitHub'a gönderir.
  Her commit'in mesajı ne yapıldığını, neden yapıldığını ve nasıl denendiğini anlatır. Kendi alanında deneyemediği şeyi
  (ör. gerçek SQL Server, emülatör) mesajda açıkça "Arda'da denenecek" diye yazar.
- **Arda:** GitHub'dan çeker; SQL scriptlerini SSMS'te çalıştırır, API'yi ve uygulamayı kendi bilgisayarında dener, geri bildirim
  verir. Kendi bilgisayarında üretilen dosyaları (scaffold çıktısı gibi) GitHub'a gönderir. Hostinge yükleme (Plesk) ve
  Google Play Console işleri Arda'dadır.

Claude, Arda'nın bilgisayarındaki terminale komut yazamaz. Bu yüzden Git işlerini Arda Android Studio'dan
(ya da GitHub Desktop'tan) yapar.

## Projeyi ilk kez almak

Android Studio: **File > New > Project from Version Control**, adres `https://github.com/ArdaYesilbas/DiyetButcem`.
Flutter uygulaması `mobil/` klasöründedir; API `api/` klasöründe Visual Studio ya da VS Code ile açılır.
Veritabanını kurma, API'yi çalıştırma ve scaffold adımları: `Docs/Kurulum.md`.

## Tipik bir tur

1. Claude kodu yazar, GitHub'a gönderir ve "gönderdim" der.
2. Arda: Android Studio'da **Git > Pull** (ya da **Git > Update Project**). Bir şey denemeden önce her zaman çek.
3. Gerekirse: yeni SQL scriptini SSMS'te çalıştır, API'yi başlat, uygulamayı emülatörde ya da telefonda dene.
4. Arda geri bildirim verir. Bilgisayarında üretilen dosya varsa onları gönderir (aşağıda).

## Arda'nın gönderdiği dosyalar

Database First'te C# sınıfları veritabanından üretilir; veritabanı Arda'nın bilgisayarında olduğu için `api/Models/` ve
`api/Data/AppDbContext.cs` dosyalarını scaffold komutu orada üretir. Bu dosyalar elle değiştirilmez.

Arda bunları gönderirken commit mesajını Claude'un hazırladığı `Docs/SonrakiCommitMesaji.txt` dosyasından kopyalar.
Böylece her commit ne yapıldığını anlatır. Dosyada eski bir mesaj kalmışsa Claude'a "yeni commit mesajı hazırla" demek yeter.

## Commit mesajı düzeni

```
Tek satırlık başlık: ne yapıldı

Neden: Bu değişiklik neden gerekti.

Ne değişti:
- Eklenen, değişen, silinen şeyler, dosya adlarıyla.

Nasıl denendi: Neyle denendi, sonuç ne; denenemeyen ne kaldı.
```

Mesajlar Türkçe yazılır, commit'ler Arda'nın adıyla atılır.

## Gizli bilgiler

- Bağlantı dizesi, sunucunun JWT anahtarı ve LLM anahtarı yalnızca `api/appsettings.Local.json` (yerel) ve
  `api/appsettings.Production.json` (sunucu) dosyalarında durur. İkisi de `.gitignore` içindedir.
- `api/appsettings.Development.json`'daki JWT anahtarı yalnızca bilgisayarda geliştirme içindir. `GELISTIRME-` ile
  başlar ve API sunucuda (Development dışındaki ortamlarda) bu anahtarla başlamayı reddeder.
- Android imza anahtarı (`.jks`) ve `mobil/android/key.properties` depoya girmez; yedeği Arda'da durur.
- Bir anahtar yanlışlıkla depoya girerse hemen sağlayıcının panelinden iptal edilip yenisi oluşturulur.

## Haftalık takip formu

Her hafta sonunda o haftanın commit başlıkları, takip formundaki "Bu hafta yaptıklarım" satırlarının kaynağıdır.
