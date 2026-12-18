/*
    DiyetBütçem: Google ile giriş, kesin kaçınılacak besinler ve fotoğraftan liste okuma sınırı

    Ne yapar:
      - Kullanici: Google hesabının kimliği (GoogleId) eklenir. Yalnızca Google ile giren kullanıcının şifresi
        olmadığı için SifreSalt ve SifreHash boş bırakılabilir; ama her hesapta en az bir giriş yolu olmalı.
      - KullaniciSevmedigi: Kesin sütunu eklenir. Kesin = 1 olan besin alerji gibi hiçbir planda yer almaz;
        Kesin = 0 olan "sevmiyorum" esnek bir tercihtir.
      - ListeOkuma: fotoğraftan liste okuma isteklerinin kaydı (kişi başına ve günlük toplam sınır için).
        Fotoğrafın kendisi hiçbir yerde saklanmaz.

    Nasıl çalıştırılır:
      01-04'ten sonra, aynı veritabanı seçiliyken çalıştırılır (F5). Hem bilgisayardaki DiyetButcemDb'de hem
      hostingdeki veritabanında çalıştırılmalı. Tekrar çalıştırmak güvenlidir. Eski API sürümü bu değişikliklerle
      çalışmaya devam eder; yeni sürüm yüklenmeden önce çalıştırılabilir.
*/

SET NOCOUNT ON;
GO

-- Güvenlik: tablolar yoksa ya da yanlış veritabanı seçiliyse hiçbir şey çalıştırılmaz.
IF OBJECT_ID(N'dbo.Kullanici', N'U') IS NULL OR COL_LENGTH(N'dbo.Besin', N'Kaynak') IS NULL
BEGIN
    RAISERROR (N'Bu veritabanında DiyetBütçem tabloları yok ya da 04_besinler.sql çalışmamış. Üstteki listeden DiyetButcemDb''yi seç.', 16, 1);
    SET NOEXEC ON;
END
GO

/* ---------- Google ile giriş ---------- */

IF COL_LENGTH(N'dbo.Kullanici', N'GoogleId') IS NULL
    ALTER TABLE dbo.Kullanici ADD GoogleId NVARCHAR(64) NULL;
GO

-- Google'ın hesaba verdiği kimlik ("sub") bir hesaba yalnızca bir kez bağlanabilir.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Kullanici_GoogleId' AND object_id = OBJECT_ID(N'dbo.Kullanici'))
    CREATE UNIQUE INDEX UX_Kullanici_GoogleId ON dbo.Kullanici (GoogleId) WHERE GoogleId IS NOT NULL;
GO

-- Sütuna CHECK kuralı bağlandıktan sonra ALTER COLUMN çalışmaz; ikinci çalıştırmada bu adım atlanır.
IF COLUMNPROPERTY(OBJECT_ID(N'dbo.Kullanici'), N'SifreSalt', 'AllowsNull') = 0
    ALTER TABLE dbo.Kullanici ALTER COLUMN SifreSalt VARBINARY(16) NULL;
IF COLUMNPROPERTY(OBJECT_ID(N'dbo.Kullanici'), N'SifreHash', 'AllowsNull') = 0
    ALTER TABLE dbo.Kullanici ALTER COLUMN SifreHash VARBINARY(32) NULL;
GO

IF OBJECT_ID(N'dbo.CK_Kullanici_Sifre', N'C') IS NULL
    ALTER TABLE dbo.Kullanici ADD CONSTRAINT CK_Kullanici_Sifre
        CHECK ((SifreSalt IS NULL AND SifreHash IS NULL) OR (SifreSalt IS NOT NULL AND SifreHash IS NOT NULL));
GO

IF OBJECT_ID(N'dbo.CK_Kullanici_GirisYolu', N'C') IS NULL
    ALTER TABLE dbo.Kullanici ADD CONSTRAINT CK_Kullanici_GirisYolu
        CHECK (SifreHash IS NOT NULL OR GoogleId IS NOT NULL);
GO

/* ---------- Kesin kaçınılacak besinler ---------- */

IF COL_LENGTH(N'dbo.KullaniciSevmedigi', N'Kesin') IS NULL
    ALTER TABLE dbo.KullaniciSevmedigi ADD Kesin BIT NOT NULL CONSTRAINT DF_KullaniciSevmedigi_Kesin DEFAULT 0;
GO

/* ---------- Fotoğraftan liste okuma ---------- */

-- Gemini'nin ücretsiz katmanında günlük istek sınırı var: kişi başına ve toplam sınır bu tablodan sayılır.
-- İki günden eski satırlar API tarafından silinir.
IF OBJECT_ID(N'dbo.ListeOkuma', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ListeOkuma (
        ListeOkumaId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_ListeOkuma PRIMARY KEY,
        KullaniciId INT NOT NULL
            CONSTRAINT FK_ListeOkuma_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
        Tarih DATETIME2(0) NOT NULL CONSTRAINT DF_ListeOkuma_Tarih DEFAULT SYSUTCDATETIME(),
        Basarili BIT NOT NULL CONSTRAINT DF_ListeOkuma_Basarili DEFAULT 0
    );

    CREATE INDEX IX_ListeOkuma_Tarih ON dbo.ListeOkuma (Tarih) INCLUDE (KullaniciId);
END
GO

-- Güvenlik kontrolü durdurduysa oturumu normale döndürür.
SET NOEXEC OFF;
GO

-- Kontrol: dört sütun da 1 olmalı.
SELECT
    CASE WHEN COL_LENGTH(N'dbo.Kullanici', N'GoogleId') IS NOT NULL THEN 1 ELSE 0 END AS GoogleId,
    CASE WHEN COLUMNPROPERTY(OBJECT_ID(N'dbo.Kullanici'), N'SifreHash', 'AllowsNull') = 1 THEN 1 ELSE 0 END AS SifresizHesap,
    CASE WHEN COL_LENGTH(N'dbo.KullaniciSevmedigi', N'Kesin') IS NOT NULL THEN 1 ELSE 0 END AS KesinKacinma,
    CASE WHEN OBJECT_ID(N'dbo.ListeOkuma', N'U') IS NOT NULL THEN 1 ELSE 0 END AS ListeOkuma;
GO

/*
    Geri almak gerekirse (önce Google ile açılmış, şifresiz hesaplar silinmeli):

    DROP TABLE IF EXISTS dbo.ListeOkuma;
    ALTER TABLE dbo.KullaniciSevmedigi DROP CONSTRAINT IF EXISTS DF_KullaniciSevmedigi_Kesin;
    ALTER TABLE dbo.KullaniciSevmedigi DROP COLUMN IF EXISTS Kesin;
    ALTER TABLE dbo.Kullanici DROP CONSTRAINT IF EXISTS CK_Kullanici_GirisYolu;
    ALTER TABLE dbo.Kullanici DROP CONSTRAINT IF EXISTS CK_Kullanici_Sifre;
    DROP INDEX IF EXISTS UX_Kullanici_GoogleId ON dbo.Kullanici;
    ALTER TABLE dbo.Kullanici DROP COLUMN IF EXISTS GoogleId;
    ALTER TABLE dbo.Kullanici ALTER COLUMN SifreSalt VARBINARY(16) NOT NULL;
    ALTER TABLE dbo.Kullanici ALTER COLUMN SifreHash VARBINARY(32) NOT NULL;
*/
