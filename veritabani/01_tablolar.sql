/*
    DiyetBütçem: veritabanı tabloları (SQL Server)

    Nasıl çalıştırılır:
      1. SSMS'te projenin veritabanını seç.
         Yerelde: önce DiyetButcemDb adında boş bir veritabanı oluştur.
         Hostingde: Plesk'te açtığın veritabanını seç.
      2. Bu dosyayı aç ve çalıştır (F5).
      3. Ardından 02_temel_veri.sql dosyasını çalıştır.

    Database First: tablolar burada kurulur, C# sınıfları api klasöründe
    "dotnet ef dbcontext scaffold" ile bu tablolardan üretilir.
    Bir tablo değişirse önce bu dosya güncellenir, sonra scaffold --force ile yeniden üretilir.

    Not: "Plan" SQL Server'da ayrılmış bir kelime olduğu için plan tablosunun adı DiyetPlani.
*/

SET NOCOUNT ON;
GO

-- Güvenlik: üstteki listede master gibi bir sistem veritabanı seçiliyse hiçbir şey çalıştırılmaz.
IF DB_NAME() IN (N'master', N'model', N'msdb', N'tempdb')
BEGIN
    RAISERROR (N'Bu script sistem veritabanında çalıştırılamaz. Üstteki listeden DiyetButcemDb''yi seçip tekrar çalıştır.', 16, 1);
    SET NOEXEC ON;
END
GO

/* ---------- Kimlik ---------- */

CREATE TABLE dbo.Yetki (
    YetkiId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_Yetki PRIMARY KEY,
    Ad NVARCHAR(30) NOT NULL CONSTRAINT UQ_Yetki_Ad UNIQUE
);
GO

CREATE TABLE dbo.Kullanici (
    KullaniciId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_Kullanici PRIMARY KEY,
    AdSoyad NVARCHAR(100) NOT NULL,
    Email NVARCHAR(150) NOT NULL CONSTRAINT UQ_Kullanici_Email UNIQUE,
    SifreSalt VARBINARY(16) NOT NULL,   -- PBKDF2 için kullanıcıya özel 16 bayt
    SifreHash VARBINARY(32) NOT NULL,   -- PBKDF2-SHA256, 100.000 tur, 32 bayt
    YetkiId INT NOT NULL CONSTRAINT FK_Kullanici_Yetki REFERENCES dbo.Yetki (YetkiId),
    OlusturmaTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_Kullanici_OlusturmaTarihi DEFAULT SYSUTCDATETIME()
);
GO

-- Refresh token'ın kendisi değil, SHA-256 özeti saklanır (8. hafta).
CREATE TABLE dbo.RefreshToken (
    RefreshTokenId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_RefreshToken PRIMARY KEY,
    KullaniciId INT NOT NULL
        CONSTRAINT FK_RefreshToken_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
    TokenHash VARBINARY(32) NOT NULL CONSTRAINT UQ_RefreshToken_TokenHash UNIQUE,
    OlusturmaTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_RefreshToken_OlusturmaTarihi DEFAULT SYSUTCDATETIME(),
    BitisTarihi DATETIME2(0) NOT NULL,
    IptalTarihi DATETIME2(0) NULL
);
GO

CREATE INDEX IX_RefreshToken_KullaniciId ON dbo.RefreshToken (KullaniciId);
GO

-- Her kullanıcıya bir satır: bütçe, dönem ve alerji bilgisi için açık onay.
CREATE TABLE dbo.KullaniciTercih (
    KullaniciId INT NOT NULL
        CONSTRAINT PK_KullaniciTercih PRIMARY KEY
        CONSTRAINT FK_KullaniciTercih_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
    Butce DECIMAL(10, 2) NULL CONSTRAINT CK_KullaniciTercih_Butce CHECK (Butce > 0),
    Donem NVARCHAR(10) NOT NULL
        CONSTRAINT DF_KullaniciTercih_Donem DEFAULT N'Hafta'
        CONSTRAINT CK_KullaniciTercih_Donem CHECK (Donem IN (N'Hafta', N'Ay')),
    AlerjiOnayi BIT NOT NULL CONSTRAINT DF_KullaniciTercih_AlerjiOnayi DEFAULT 0,
    GuncellemeTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_KullaniciTercih_GuncellemeTarihi DEFAULT SYSUTCDATETIME()
);
GO

/* ---------- Besinler ---------- */

CREATE TABLE dbo.BesinGrubu (
    BesinGrubuId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_BesinGrubu PRIMARY KEY,
    Ad NVARCHAR(50) NOT NULL CONSTRAINT UQ_BesinGrubu_Ad UNIQUE
);
GO

-- Besin değerleri 100 g başına (TürKomp ve USDA; 04_besinler.sql Kaynak kolonunu ekler).
-- Fiyat bir paket içindir: gram maliyeti = PaketFiyat / PaketGram (PaketGram yenilebilir gramdır).
CREATE TABLE dbo.Besin (
    BesinId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_Besin PRIMARY KEY,
    Ad NVARCHAR(100) NOT NULL CONSTRAINT UQ_Besin_Ad UNIQUE,
    BesinGrubuId INT NOT NULL CONSTRAINT FK_Besin_BesinGrubu REFERENCES dbo.BesinGrubu (BesinGrubuId),
    Kcal100 DECIMAL(6, 1) NOT NULL CONSTRAINT CK_Besin_Kcal100 CHECK (Kcal100 >= 0),
    Protein100 DECIMAL(5, 1) NOT NULL CONSTRAINT CK_Besin_Protein100 CHECK (Protein100 >= 0),
    Yag100 DECIMAL(5, 1) NOT NULL CONSTRAINT CK_Besin_Yag100 CHECK (Yag100 >= 0),
    Karb100 DECIMAL(5, 1) NOT NULL CONSTRAINT CK_Besin_Karb100 CHECK (Karb100 >= 0),
    PaketFiyat DECIMAL(10, 2) NULL CONSTRAINT CK_Besin_PaketFiyat CHECK (PaketFiyat > 0),
    PaketGram DECIMAL(8, 1) NULL CONSTRAINT CK_Besin_PaketGram CHECK (PaketGram > 0),
    FiyatTarihi DATE NULL,
    KetoUygun BIT NOT NULL CONSTRAINT DF_Besin_KetoUygun DEFAULT 0,
    Vejetaryen BIT NOT NULL CONSTRAINT DF_Besin_Vejetaryen DEFAULT 0,
    Vegan BIT NOT NULL CONSTRAINT DF_Besin_Vegan DEFAULT 0,
    Aktif BIT NOT NULL CONSTRAINT DF_Besin_Aktif DEFAULT 1,
    -- Fiyat ya hiç yok ya da paketiyle birlikte var.
    CONSTRAINT CK_Besin_FiyatPaket CHECK (
        (PaketFiyat IS NULL AND PaketGram IS NULL)
        OR (PaketFiyat IS NOT NULL AND PaketGram IS NOT NULL)
    )
);
GO

CREATE INDEX IX_Besin_BesinGrubuId ON dbo.Besin (BesinGrubuId);
GO

-- Ev ölçüleri: "1 adet yumurta = 50 g", "1 avuç badem = 30 g" gibi.
CREATE TABLE dbo.BesinOlcu (
    BesinOlcuId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_BesinOlcu PRIMARY KEY,
    BesinId INT NOT NULL CONSTRAINT FK_BesinOlcu_Besin REFERENCES dbo.Besin (BesinId) ON DELETE CASCADE,
    Birim NVARCHAR(30) NOT NULL,
    Gram DECIMAL(8, 1) NOT NULL CONSTRAINT CK_BesinOlcu_Gram CHECK (Gram > 0),
    CONSTRAINT UQ_BesinOlcu_BesinId_Birim UNIQUE (BesinId, Birim)
);
GO

/* ---------- Alerjenler ve tercihler ---------- */

CREATE TABLE dbo.Alerjen (
    AlerjenId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_Alerjen PRIMARY KEY,
    Ad NVARCHAR(60) NOT NULL CONSTRAINT UQ_Alerjen_Ad UNIQUE
);
GO

CREATE TABLE dbo.BesinAlerjen (
    BesinId INT NOT NULL CONSTRAINT FK_BesinAlerjen_Besin REFERENCES dbo.Besin (BesinId) ON DELETE CASCADE,
    AlerjenId INT NOT NULL CONSTRAINT FK_BesinAlerjen_Alerjen REFERENCES dbo.Alerjen (AlerjenId),
    CONSTRAINT PK_BesinAlerjen PRIMARY KEY (BesinId, AlerjenId)
);
GO

CREATE TABLE dbo.KullaniciAlerjen (
    KullaniciId INT NOT NULL
        CONSTRAINT FK_KullaniciAlerjen_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
    AlerjenId INT NOT NULL CONSTRAINT FK_KullaniciAlerjen_Alerjen REFERENCES dbo.Alerjen (AlerjenId),
    CONSTRAINT PK_KullaniciAlerjen PRIMARY KEY (KullaniciId, AlerjenId)
);
GO

-- "Sevmiyorum" listesi. Alerjiden farklı olarak kullanıcı istediği zaman geri alabilir.
CREATE TABLE dbo.KullaniciSevmedigi (
    KullaniciId INT NOT NULL
        CONSTRAINT FK_KullaniciSevmedigi_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
    BesinId INT NOT NULL CONSTRAINT FK_KullaniciSevmedigi_Besin REFERENCES dbo.Besin (BesinId),
    EklenmeTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_KullaniciSevmedigi_EklenmeTarihi DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_KullaniciSevmedigi PRIMARY KEY (KullaniciId, BesinId)
);
GO

/* ---------- Diyet listeleri ---------- */

-- Silme yumuşaktır (Silindi = 1); sorgular silinmişleri filtreler (9. hafta).
CREATE TABLE dbo.DiyetListesi (
    DiyetListesiId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_DiyetListesi PRIMARY KEY,
    KullaniciId INT NOT NULL
        CONSTRAINT FK_DiyetListesi_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
    Baslik NVARCHAR(100) NOT NULL,
    Kaynak NVARCHAR(10) NOT NULL CONSTRAINT CK_DiyetListesi_Kaynak CHECK (Kaynak IN (N'Foto', N'Elle')),
    DiyetTuru NVARCHAR(30) NULL,
    OlusturmaTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_DiyetListesi_OlusturmaTarihi DEFAULT SYSUTCDATETIME(),
    Silindi BIT NOT NULL CONSTRAINT DF_DiyetListesi_Silindi DEFAULT 0
);
GO

CREATE INDEX IX_DiyetListesi_KullaniciId ON dbo.DiyetListesi (KullaniciId);
GO

-- Aynı öğünde aynı SecenekNo'ya sahip kalemler "veya"lı alternatiflerdir ("badem veya ceviz").
-- SecenekNo = 0: alternatifi olmayan kalem. BesinId boşsa besin henüz eşleştirilmemiştir.
CREATE TABLE dbo.ListeKalemi (
    ListeKalemiId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_ListeKalemi PRIMARY KEY,
    DiyetListesiId INT NOT NULL
        CONSTRAINT FK_ListeKalemi_DiyetListesi REFERENCES dbo.DiyetListesi (DiyetListesiId) ON DELETE CASCADE,
    Ogun NVARCHAR(10) NOT NULL
        CONSTRAINT CK_ListeKalemi_Ogun CHECK (Ogun IN (N'kahvalti', N'ara1', N'ogle', N'ara2', N'aksam', N'gece')),
    HamMetin NVARCHAR(200) NOT NULL,
    BesinId INT NULL CONSTRAINT FK_ListeKalemi_Besin REFERENCES dbo.Besin (BesinId),
    Miktar DECIMAL(8, 2) NULL,
    Birim NVARCHAR(30) NULL,
    Gram DECIMAL(8, 1) NULL,
    SecenekNo TINYINT NOT NULL CONSTRAINT DF_ListeKalemi_SecenekNo DEFAULT 0,
    Sira SMALLINT NOT NULL CONSTRAINT DF_ListeKalemi_Sira DEFAULT 0
);
GO

CREATE INDEX IX_ListeKalemi_DiyetListesiId ON dbo.ListeKalemi (DiyetListesiId);
GO

/* ---------- Planlar ---------- */

-- IstekAnahtari: Idempotency-Key başlığı; aynı anahtarla gelen ikinci istek yeni plan açmaz.
-- Surum: eski sürümle gelen güncelleme 409 alır (9. hafta).
CREATE TABLE dbo.DiyetPlani (
    DiyetPlaniId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_DiyetPlani PRIMARY KEY,
    KullaniciId INT NOT NULL
        CONSTRAINT FK_DiyetPlani_Kullanici REFERENCES dbo.Kullanici (KullaniciId) ON DELETE CASCADE,
    DiyetListesiId INT NOT NULL CONSTRAINT FK_DiyetPlani_DiyetListesi REFERENCES dbo.DiyetListesi (DiyetListesiId),
    BaslangicTarihi DATE NOT NULL,
    GunSayisi SMALLINT NOT NULL CONSTRAINT CK_DiyetPlani_GunSayisi CHECK (GunSayisi IN (7, 30)),
    Butce DECIMAL(10, 2) NOT NULL CONSTRAINT CK_DiyetPlani_Butce CHECK (Butce > 0),
    TahminiMaliyet DECIMAL(10, 2) NOT NULL CONSTRAINT CK_DiyetPlani_TahminiMaliyet CHECK (TahminiMaliyet >= 0),
    IstekAnahtari UNIQUEIDENTIFIER NOT NULL,
    OlusturmaTarihi DATETIME2(0) NOT NULL CONSTRAINT DF_DiyetPlani_OlusturmaTarihi DEFAULT SYSUTCDATETIME(),
    Surum ROWVERSION NOT NULL,
    Silindi BIT NOT NULL CONSTRAINT DF_DiyetPlani_Silindi DEFAULT 0,
    CONSTRAINT UQ_DiyetPlani_KullaniciId_IstekAnahtari UNIQUE (KullaniciId, IstekAnahtari)
);
GO

-- DegisimNedeni boşsa kalem diyetisyenin listesindeki besindir.
CREATE TABLE dbo.PlanKalemi (
    PlanKalemiId INT IDENTITY (1, 1) NOT NULL CONSTRAINT PK_PlanKalemi PRIMARY KEY,
    DiyetPlaniId INT NOT NULL
        CONSTRAINT FK_PlanKalemi_DiyetPlani REFERENCES dbo.DiyetPlani (DiyetPlaniId) ON DELETE CASCADE,
    GunNo SMALLINT NOT NULL CONSTRAINT CK_PlanKalemi_GunNo CHECK (GunNo BETWEEN 1 AND 30),
    Ogun NVARCHAR(10) NOT NULL
        CONSTRAINT CK_PlanKalemi_Ogun CHECK (Ogun IN (N'kahvalti', N'ara1', N'ogle', N'ara2', N'aksam', N'gece')),
    BesinId INT NOT NULL CONSTRAINT FK_PlanKalemi_Besin REFERENCES dbo.Besin (BesinId),
    Gram DECIMAL(8, 1) NOT NULL CONSTRAINT CK_PlanKalemi_Gram CHECK (Gram > 0),
    Maliyet DECIMAL(10, 2) NOT NULL CONSTRAINT CK_PlanKalemi_Maliyet CHECK (Maliyet >= 0),
    ListeKalemiId INT NULL CONSTRAINT FK_PlanKalemi_ListeKalemi REFERENCES dbo.ListeKalemi (ListeKalemiId),
    DegisimNedeni NVARCHAR(20) NULL
        CONSTRAINT CK_PlanKalemi_DegisimNedeni
        CHECK (DegisimNedeni IN (N'Butce', N'Alerji', N'Sevmiyor', N'Cesitlilik', N'Kullanici')),
    Sira SMALLINT NOT NULL CONSTRAINT DF_PlanKalemi_Sira DEFAULT 0
);
GO

CREATE INDEX IX_PlanKalemi_DiyetPlaniId_GunNo ON dbo.PlanKalemi (DiyetPlaniId, GunNo);
GO

-- Güvenlik kontrolü durdurduysa oturumu normale döndürür.
SET NOEXEC OFF;
GO

/*
    Baştan kurmak gerekirse (TÜM VERİ SİLİNİR, hostingde dikkat!) aşağıdaki satırları
    seçip çalıştır, sonra bu dosyayı ve ardından 02, 03... scriptlerini sırayla yeniden çalıştır:

    DROP TABLE IF EXISTS dbo.DogrulamaKodu, dbo.PlanKalemi, dbo.DiyetPlani, dbo.ListeKalemi, dbo.DiyetListesi,
        dbo.KullaniciSevmedigi, dbo.KullaniciAlerjen, dbo.BesinAlerjen, dbo.Alerjen,
        dbo.BesinOlcu, dbo.Besin, dbo.BesinGrubu, dbo.KullaniciTercih, dbo.RefreshToken,
        dbo.Kullanici, dbo.Yetki;
*/
