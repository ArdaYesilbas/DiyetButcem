/*
    DiyetBütçem: web'den hesap silme kodu

    Ne yapar:
      - DogrulamaKodu: Amac sütununa "HesapSilme" değeri eklenir. Web'deki hesap silme sayfası
        (https://api.ardayesilbas.com.tr/hesap-silme) e-postaya bu amaçla 6 haneli kod gönderir; kodu giren
        kullanıcının hesabı ve bütün verileri silinir (Google Play'in hesap silme kuralı).
      - Tablolarda başka değişiklik yoktur. Uygulamadan silme (Profil → Hesabımı sil) bu scripte bağlı değildir.

    Nasıl çalıştırılır:
      01-05'ten sonra, aynı veritabanı seçiliyken çalıştırılır (F5). Hem bilgisayardaki DiyetButcemDb'de hem
      hostingdeki veritabanında çalıştırılmalı. Tekrar çalıştırmak güvenlidir. Eski API sürümü bu değişiklikle
      çalışmaya devam eder; yeni sürüm yüklenmeden önce çalıştırılabilir. Scaffold gerekmez (C# sınıfları değişmez).
*/

SET NOCOUNT ON;
GO

-- Güvenlik: tablo yoksa ya da yanlış veritabanı seçiliyse hiçbir şey çalıştırılmaz.
IF OBJECT_ID(N'dbo.DogrulamaKodu', N'U') IS NULL OR OBJECT_ID(N'dbo.ListeOkuma', N'U') IS NULL
BEGIN
    RAISERROR (N'Bu veritabanında DiyetBütçem tabloları yok ya da 03/05 scriptleri çalışmamış. Üstteki listeden DiyetButcemDb''yi seç.', 16, 1);
    SET NOEXEC ON;
END
GO

-- CHECK kuralı yeni değerle yeniden kurulur. Kural zaten "HesapSilme"yi içeriyorsa bu adım atlanır.
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_DogrulamaKodu_Amac'
      AND parent_object_id = OBJECT_ID(N'dbo.DogrulamaKodu')
      AND definition LIKE N'%HesapSilme%')
BEGIN
    BEGIN TRANSACTION;
    ALTER TABLE dbo.DogrulamaKodu DROP CONSTRAINT IF EXISTS CK_DogrulamaKodu_Amac;
    ALTER TABLE dbo.DogrulamaKodu ADD CONSTRAINT CK_DogrulamaKodu_Amac
        CHECK (Amac IN (N'EpostaDogrulama', N'SifreSifirlama', N'HesapSilme'));
    COMMIT TRANSACTION;
END
GO

-- Güvenlik kontrolü durdurduysa oturumu normale döndürür.
SET NOEXEC OFF;
GO

-- Kontrol: 1 olmalı.
SELECT
    CASE WHEN EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE name = N'CK_DogrulamaKodu_Amac' AND definition LIKE N'%HesapSilme%') THEN 1 ELSE 0 END AS HesapSilmeKodu;
GO

/*
    Geri almak gerekirse (önce HesapSilme amaçlı kodlar silinmeli):

    DELETE FROM dbo.DogrulamaKodu WHERE Amac = N'HesapSilme';
    ALTER TABLE dbo.DogrulamaKodu DROP CONSTRAINT CK_DogrulamaKodu_Amac;
    ALTER TABLE dbo.DogrulamaKodu ADD CONSTRAINT CK_DogrulamaKodu_Amac
        CHECK (Amac IN (N'EpostaDogrulama', N'SifreSifirlama'));
*/
