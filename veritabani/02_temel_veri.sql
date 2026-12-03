/*
    DiyetBütçem: temel veriler (roller, besin grupları, 14 alerjen)

    01_tablolar.sql'den sonra, aynı veritabanı seçiliyken bir kez çalıştırılır.
    Sonra 03_eposta_dogrulama.sql çalıştırılır. Besinler (değerleri ve fiyatlarıyla) ayrı bir dosyada gelecek.
*/

SET NOCOUNT ON;
GO

-- Güvenlik: tablolar yoksa ya da yanlış veritabanı seçiliyse hiçbir şey çalıştırılmaz.
IF OBJECT_ID(N'dbo.Yetki', N'U') IS NULL
BEGIN
    RAISERROR (N'Tablolar bu veritabanında yok. Üstteki listeden DiyetButcemDb''yi seç; önce 01_tablolar.sql çalışmış olmalı.', 16, 1);
    SET NOEXEC ON;
END
GO

INSERT INTO dbo.Yetki (Ad)
VALUES
    (N'Admin'),
    (N'Uye');
GO

-- Değişim aynı grubun dışına çıkmaz: somonun yerine tavuk veya yumurta gelebilir, ekmek gelemez.
INSERT INTO dbo.BesinGrubu (Ad)
VALUES
    (N'Et, tavuk, balık ve yumurta'),
    (N'Süt ve yoğurt'),
    (N'Peynir'),
    (N'Tahıl ve ekmek'),
    (N'Kurubaklagil'),
    (N'Sebze'),
    (N'Meyve'),
    (N'Yağ, zeytin ve yağlı tohum'),
    (N'İçecek');
GO

-- Gıda etiketlerinde belirtilmesi zorunlu 14 alerjen grubu
-- (Türk Gıda Kodeksi Gıda Etiketleme ve Tüketicileri Bilgilendirme Yönetmeliği, Ek-1).
INSERT INTO dbo.Alerjen (Ad)
VALUES
    (N'Gluten'),
    (N'Kabuklu deniz ürünleri'),
    (N'Yumurta'),
    (N'Balık'),
    (N'Yer fıstığı'),
    (N'Soya'),
    (N'Süt'),
    (N'Sert kabuklu meyveler'),
    (N'Kereviz'),
    (N'Hardal'),
    (N'Susam'),
    (N'Sülfit'),
    (N'Acı bakla'),
    (N'Yumuşakçalar');
GO

-- Güvenlik kontrolü durdurduysa oturumu normale döndürür.
SET NOEXEC OFF;
GO

/*
    Admin hesabı: önce uygulamadan normal kayıt ol, sonra e-postanı yazıp bunu çalıştır.
    (Kayıt olan herkes Uye olur; Admin yalnızca buradan atanır.)

    UPDATE dbo.Kullanici
    SET YetkiId = (SELECT YetkiId FROM dbo.Yetki WHERE Ad = N'Admin')
    WHERE Email = N'senin@epostan.com';
*/
