/*
    DiyetBütçem: e-posta doğrulama ve şifre sıfırlama (SQL Server)

    Ne ekler:
      - Kullanici.EpostaDogrulandi: kullanıcı e-postasına gelen kodu girdi mi?
      - DogrulamaKodu tablosu: e-posta doğrulama ve şifre sıfırlama için gönderilen 6 haneli kodlar.

    Nasıl çalıştırılır:
      01_tablolar.sql ve 02_temel_veri.sql'den sonra, aynı veritabanı seçiliyken çalıştırılır (F5).
      Hem bilgisayardaki DiyetButcemDb'de hem hostingdeki veritabanında bir kez çalıştırılmalı.
      İki kez çalıştırılırsa bir şey bozulmaz: var olan kolonu ve tabloyu atlar.

    Mevcut kullanıcılar "doğrulanmamış" başlar; uygulama onlardan da bir kez kod ister.
*/

SET NOCOUNT ON;
GO

-- Güvenlik: tablolar yoksa ya da yanlış veritabanı seçiliyse hiçbir şey çalıştırılmaz.
IF OBJECT_ID(N'dbo.Kullanici', N'U') IS NULL
BEGIN
    RAISERROR (N'Kullanici tablosu bu veritabanında yok. Üstteki listeden DiyetButcemDb''yi seç; önce 01 ve 02 çalışmış olmalı.', 16, 1);
    SET NOEXEC ON;
END
GO

IF COL_LENGTH(N'dbo.Kullanici', N'EpostaDogrulandi') IS NULL
BEGIN
    ALTER TABLE dbo.Kullanici
        ADD EpostaDogrulandi BIT NOT NULL CONSTRAINT DF_Kullanici_EpostaDogrulandi DEFAULT 0;
END
GO

-- Kodun kendisi saklanmaz; KodHash = HMAC-SHA256 (anahtar sunucudadır). Veritabanı sızsa bile
-- 6 haneli kodlar denenerek bulunamaz.
-- Bir kullanıcıya aynı amaçla birden çok kod gitmiş olabilir; yalnızca en son gönderilen geçerlidir.
IF OBJECT_ID(N'dbo.DogrulamaKodu', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DogrulamaKodu (
        DogrulamaKoduId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_DogrulamaKodu PRIMARY KEY,
        KullaniciId INT NOT NULL
            CONSTRAINT FK_DogrulamaKodu_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
        Amac NVARCHAR(20) NOT NULL
            CONSTRAINT CK_DogrulamaKodu_Amac CHECK (Amac IN (N'EpostaDogrulama', N'SifreSifirlama')),
        KodHash VARBINARY(32) NOT NULL,
        DenemeSayisi TINYINT NOT NULL CONSTRAINT DF_DogrulamaKodu_DenemeSayisi DEFAULT 0,
        OlusturmaTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_DogrulamaKodu_OlusturmaTarihi DEFAULT SYSUTCDATETIME(),
        BitisTarihi DATETIME2(0) NOT NULL,
        KullanimTarihi DATETIME2(0) NULL
    );

    CREATE INDEX IX_DogrulamaKodu_KullaniciId_Amac ON dbo.DogrulamaKodu (KullaniciId, Amac);
END
GO

-- Güvenlik kontrolü durdurduysa oturumu normale döndürür.
SET NOEXEC OFF;
GO

-- Kontrol: sonuçtaki iki sütun da 1 yazmalı.
SELECT
    CASE WHEN COL_LENGTH(N'dbo.Kullanici', N'EpostaDogrulandi') IS NOT NULL THEN 1 ELSE 0 END AS EpostaDogrulandiKolonu,
    CASE WHEN OBJECT_ID(N'dbo.DogrulamaKodu', N'U') IS NOT NULL THEN 1 ELSE 0 END AS DogrulamaKoduTablosu;
GO

/*
    Geri almak gerekirse (doğrulama bilgileri silinir):

    DROP TABLE IF EXISTS dbo.DogrulamaKodu;
    ALTER TABLE dbo.Kullanici DROP CONSTRAINT IF EXISTS DF_Kullanici_EpostaDogrulandi;
    ALTER TABLE dbo.Kullanici DROP COLUMN IF EXISTS EpostaDogrulandi;
*/
