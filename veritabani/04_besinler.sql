/*
    DiyetBütçem: besin veritabanı (140 besin, 194 ev ölçüsü, 50 alerjen bağı)

    Bu dosya veritabani/kaynak/besinler_uret.py ile üretilir; elle düzenlemeyin.
    Kaynaklar ve hesap yöntemi: veritabani/kaynak/README.md

    Besin değerleri (100 g yenilebilir kısım; karbonhidrat lif hariç):
      - TürKomp, Ulusal Gıda Kompozisyon Veri Tabanı, versiyon 1.0, https://turkomp.tarimorman.gov.tr/
      - USDA FoodData Central, SR Legacy (Release 28), https://fdc.nal.usda.gov/
    Fiyatlar: marketfiyati.org.tr, 4 Aralık 2026 (123 besinde; kaynağı olmayan fiyat boş).
    PaketGram yenilebilir gramdır: 1 kg muzun paketi, kabuğu düşülerek 640 g yazılır.

    Ne yapar:
      - Besin tablosuna Kaynak kolonunu ekler (yoksa).
      - "Şeker ve tatlılar" besin grubunu ekler (yoksa).
      - Besinleri ada göre ekler ya da günceller; ölçülerini ve alerjenlerini bu listeye eşitler.

    Nasıl çalıştırılır:
      01, 02 ve 03'ten sonra, aynı veritabanı seçiliyken çalıştırılır (F5).
      Hem bilgisayardaki DiyetButcemDb'de hem hostingdeki veritabanında çalıştırılmalı.
      Tekrar çalıştırmak güvenlidir: fiyatlar güncellenince yeniden çalıştırılabilir.
      Kullanıcıların "sevmediğim besinler" seçimleri silinmez.
*/

SET NOCOUNT ON;
GO

-- Güvenlik: tablolar yoksa ya da yanlış veritabanı seçiliyse hiçbir şey çalıştırılmaz.
IF OBJECT_ID(N'dbo.Besin', N'U') IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.BesinGrubu)
BEGIN
    RAISERROR (N'Besin tabloları bu veritabanında yok ya da boş. Üstteki listeden DiyetButcemDb''yi seç; önce 01, 02 ve 03 çalışmış olmalı.', 16, 1);
    SET NOEXEC ON;
END
GO

IF COL_LENGTH(N'dbo.Besin', N'Kaynak') IS NULL
    ALTER TABLE dbo.Besin ADD Kaynak NVARCHAR(60) NULL;
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF NOT EXISTS (SELECT 1 FROM dbo.BesinGrubu WHERE Ad = N'Şeker ve tatlılar')
    INSERT INTO dbo.BesinGrubu (Ad) VALUES (N'Şeker ve tatlılar');

DECLARE @Besin TABLE (
    Ad NVARCHAR(100) NOT NULL PRIMARY KEY,
    Grup NVARCHAR(50) NOT NULL,
    Kcal100 DECIMAL(6, 1) NOT NULL,
    Protein100 DECIMAL(5, 1) NOT NULL,
    Yag100 DECIMAL(5, 1) NOT NULL,
    Karb100 DECIMAL(5, 1) NOT NULL,
    PaketFiyat DECIMAL(10, 2) NULL,
    PaketGram DECIMAL(8, 1) NULL,
    FiyatTarihi DATE NULL,
    KetoUygun BIT NOT NULL,
    Vejetaryen BIT NOT NULL,
    Vegan BIT NOT NULL,
    Kaynak NVARCHAR(60) NOT NULL
);

INSERT INTO @Besin (Ad, Grup, Kcal100, Protein100, Yag100, Karb100, PaketFiyat, PaketGram, FiyatTarihi, KetoUygun, Vejetaryen, Vegan, Kaynak)
VALUES
    (N'Yumurta', N'Et, tavuk, balık ve yumurta', 143.0, 12.6, 9.5, 0.7, 70.00, 500.0, '2026-12-04', 1, 1, 0, N'USDA SR28 #01123'),
    (N'Tavuk göğsü', N'Et, tavuk, balık ve yumurta', 120.0, 22.5, 2.6, 0.0, 329.00, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #05062'),
    (N'Tavuk but (kemiksiz)', N'Et, tavuk, balık ve yumurta', 121.0, 19.7, 4.1, 0.0, 154.47, 750.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #05096'),
    (N'Hindi göğsü', N'Et, tavuk, balık ve yumurta', 114.0, 23.7, 1.5, 0.1, 527.94, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #05219'),
    (N'Dana kıyma (az yağlı)', N'Et, tavuk, balık ve yumurta', 176.0, 20.0, 10.0, 0.0, 831.90, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #23562'),
    (N'Dana kıyma', N'Et, tavuk, balık ve yumurta', 254.0, 17.2, 20.0, 0.0, 697.50, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #23572'),
    (N'Dana kuşbaşı', N'Et, tavuk, balık ve yumurta', 121.0, 23.6, 2.9, 0.0, 807.08, 990.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #23354'),
    (N'Kuzu kuşbaşı', N'Et, tavuk, balık ve yumurta', 134.0, 20.2, 5.3, 0.0, 675.98, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #17059'),
    (N'Somon', N'Et, tavuk, balık ve yumurta', 208.0, 20.4, 13.4, 0.0, 998.00, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #15236'),
    (N'Levrek', N'Et, tavuk, balık ve yumurta', 128.0, 19.5, 5.6, 0.0, 455.78, 470.0, '2026-12-04', 1, 0, 0, N'TürKomp #85'),
    (N'Çipura', N'Et, tavuk, balık ve yumurta', 130.0, 19.1, 6.0, 0.0, 474.95, 470.0, '2026-12-04', 1, 0, 0, N'TürKomp #511'),
    (N'Hamsi', N'Et, tavuk, balık ve yumurta', 197.0, 17.0, 14.4, 0.0, 398.00, 1000.0, '2026-12-04', 1, 0, 0, N'TürKomp #81'),
    (N'Uskumru', N'Et, tavuk, balık ve yumurta', 205.0, 18.6, 13.9, 0.0, NULL, NULL, NULL, 1, 0, 0, N'USDA SR28 #15046'),
    (N'Ton balığı (konserve)', N'Et, tavuk, balık ve yumurta', 198.0, 29.1, 8.2, 0.0, 1496.83, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #15119'),
    (N'Karides', N'Et, tavuk, balık ve yumurta', 71.0, 13.6, 1.0, 0.9, 599.00, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #15149'),
    (N'Kalamar', N'Et, tavuk, balık ve yumurta', 92.0, 15.6, 1.4, 3.1, 578.50, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #15175'),
    (N'Midye', N'Et, tavuk, balık ve yumurta', 86.0, 11.9, 2.2, 3.7, 558.00, 1000.0, '2026-12-04', 1, 0, 0, N'USDA SR28 #15164'),
    (N'Süt (tam yağlı)', N'Süt ve yoğurt', 61.0, 3.3, 3.0, 5.1, 70.72, 1031.3, '2026-12-04', 0, 1, 0, N'TürKomp #16'),
    (N'Süt (yarım yağlı)', N'Süt ve yoğurt', 47.0, 2.9, 1.5, 5.4, 57.50, 1031.3, '2026-12-04', 0, 1, 0, N'TürKomp #19'),
    (N'Yoğurt (tam yağlı)', N'Süt ve yoğurt', 69.0, 4.5, 3.8, 4.2, 104.97, 1000.0, '2026-12-04', 1, 1, 0, N'TürKomp #4'),
    (N'Yoğurt (az yağlı)', N'Süt ve yoğurt', 49.0, 4.3, 1.8, 3.9, 61.33, 1000.0, '2026-12-04', 0, 1, 0, N'TürKomp #3'),
    (N'Süzme yoğurt', N'Süt ve yoğurt', 124.0, 7.9, 8.8, 3.1, 213.27, 1000.0, '2026-12-04', 1, 1, 0, N'TürKomp #642'),
    (N'Kefir', N'Süt ve yoğurt', 58.0, 3.3, 3.7, 3.1, 114.25, 1031.3, '2026-12-04', 0, 1, 0, N'TürKomp #464'),
    (N'Ayran', N'Süt ve yoğurt', 37.0, 2.0, 2.0, 2.7, 54.50, 1031.3, '2026-12-04', 0, 1, 0, N'TürKomp #700'),
    (N'Beyaz peynir (tam yağlı)', N'Peynir', 309.0, 16.0, 23.6, 8.2, 389.38, 1000.0, '2026-12-04', 1, 1, 0, N'TürKomp #8'),
    (N'Beyaz peynir (az yağlı)', N'Peynir', 185.0, 16.5, 7.8, 12.4, 249.25, 1000.0, '2026-12-04', 0, 1, 0, N'TürKomp #7'),
    (N'Kaşar peyniri', N'Peynir', 353.0, 27.0, 26.1, 2.6, 580.90, 1000.0, '2026-12-04', 1, 1, 0, N'TürKomp #11'),
    (N'Lor peyniri', N'Peynir', 81.0, 10.5, 2.3, 4.8, 292.90, 1000.0, '2026-12-04', 1, 1, 0, N'USDA SR28 #01015'),
    (N'Çökelek', N'Peynir', 177.0, 26.9, 7.3, 1.0, NULL, NULL, NULL, 1, 1, 0, N'TürKomp #552'),
    (N'Beyaz ekmek', N'Tahıl ve ekmek', 276.0, 9.4, 3.2, 50.1, 17.50, 200, '2026-04-01', 0, 1, 1, N'TürKomp #126'),
    (N'Tam buğday ekmeği', N'Tahıl ve ekmek', 258.0, 10.8, 3.4, 43.7, 252.15, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #128'),
    (N'Çavdar ekmeği', N'Tahıl ve ekmek', 254.0, 10.0, 2.8, 44.5, 230.00, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #124'),
    (N'Kepekli ekmek', N'Tahıl ve ekmek', 246.0, 10.5, 3.4, 38.6, 111.25, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #127'),
    (N'Yulaf ekmeği', N'Tahıl ve ekmek', 259.0, 10.1, 4.1, 42.9, NULL, NULL, NULL, 0, 1, 1, N'TürKomp #150'),
    (N'Simit', N'Tahıl ve ekmek', 368.0, 12.1, 16.5, 38.4, 270.59, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #623'),
    (N'Lavaş', N'Tahıl ve ekmek', 284.0, 7.0, 2.2, 57.5, 258.84, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #678'),
    (N'Yulaf ezmesi', N'Tahıl ve ekmek', 379.0, 13.2, 6.5, 57.6, 199.92, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #08120'),
    (N'Bulgur', N'Tahıl ve ekmek', 357.0, 12.1, 4.0, 65.0, 49.97, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #460'),
    (N'Pirinç', N'Tahıl ve ekmek', 365.0, 7.1, 0.7, 78.7, 88.47, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #20044'),
    (N'Esmer pirinç', N'Tahıl ve ekmek', 367.0, 7.5, 3.2, 72.7, NULL, NULL, NULL, 0, 1, 1, N'USDA SR28 #20036'),
    (N'Makarna', N'Tahıl ve ekmek', 371.0, 13.0, 1.5, 71.5, 59.50, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #20120'),
    (N'Tam buğday makarna', N'Tahıl ve ekmek', 352.0, 13.9, 2.9, 64.2, 142.71, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #20124'),
    (N'Karabuğday', N'Tahıl ve ekmek', 346.0, 11.7, 2.7, 64.7, 209.00, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #20009'),
    (N'Kinoa', N'Tahıl ve ekmek', 368.0, 14.1, 6.1, 57.2, 585.90, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #20035'),
    (N'Kuskus', N'Tahıl ve ekmek', 376.0, 12.8, 0.6, 72.4, 55.90, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #20028'),
    (N'Mısır (konserve)', N'Tahıl ve ekmek', 67.0, 2.3, 1.2, 12.3, 157.11, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11172'),
    (N'Patates', N'Tahıl ve ekmek', 77.0, 2.1, 0.1, 15.4, 38.45, 750.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11352'),
    (N'Tatlı patates', N'Tahıl ve ekmek', 86.0, 1.6, 0.1, 17.1, 89.95, 720.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11507'),
    (N'Kırmızı mercimek', N'Kurubaklagil', 358.0, 23.9, 2.2, 52.3, 89.50, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16144'),
    (N'Yeşil mercimek', N'Kurubaklagil', 352.0, 24.6, 1.1, 52.7, 75.00, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16069'),
    (N'Nohut', N'Kurubaklagil', 378.0, 20.5, 6.0, 50.8, 89.75, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16056'),
    (N'Kuru fasulye', N'Kurubaklagil', 333.0, 23.4, 0.9, 45.1, 94.72, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16049'),
    (N'Barbunya', N'Kurubaklagil', 335.0, 23.0, 1.2, 35.3, 169.90, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16019'),
    (N'Börülce', N'Kurubaklagil', 336.0, 23.5, 1.3, 49.4, 250.00, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16062'),
    (N'Leblebi', N'Kurubaklagil', 395.0, 21.6, 7.5, 54.4, 274.75, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #499'),
    (N'Domates', N'Sebze', 18.0, 0.9, 0.2, 2.7, 74.47, 910.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11529'),
    (N'Salatalık', N'Sebze', 15.0, 0.7, 0.1, 3.1, 119.47, 970.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11205'),
    (N'Marul', N'Sebze', 17.0, 1.2, 0.3, 1.2, 64.50, 626.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11251'),
    (N'Kıvırcık', N'Sebze', 15.0, 1.4, 0.2, 1.6, 84.70, 360.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11253'),
    (N'Roka', N'Sebze', 25.0, 2.6, 0.7, 2.1, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #11959'),
    (N'Maydanoz', N'Sebze', 36.0, 3.0, 0.8, 3.0, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #11297'),
    (N'Dereotu', N'Sebze', 43.0, 3.5, 1.1, 4.9, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #02045'),
    (N'Taze soğan', N'Sebze', 32.0, 1.8, 0.2, 4.7, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #11291'),
    (N'Kuru soğan', N'Sebze', 40.0, 1.1, 0.1, 7.6, 35.00, 900.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11282'),
    (N'Sarımsak', N'Sebze', 149.0, 6.4, 0.5, 31.0, 199.77, 870.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11215'),
    (N'Yeşil biber', N'Sebze', 20.0, 0.9, 0.2, 2.9, 99.47, 820.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11333'),
    (N'Kırmızı biber (kapya)', N'Sebze', 31.0, 1.0, 0.3, 3.9, 124.45, 820.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11821'),
    (N'Havuç', N'Sebze', 41.0, 0.9, 0.2, 6.8, 42.42, 890.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11124'),
    (N'Kabak', N'Sebze', 17.0, 1.2, 0.3, 2.1, 79.95, 950.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11477'),
    (N'Patlıcan', N'Sebze', 25.0, 1.0, 0.2, 2.9, 99.95, 810.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11209'),
    (N'Ispanak', N'Sebze', 23.0, 2.9, 0.4, 1.4, 84.93, 720.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11457'),
    (N'Brokoli', N'Sebze', 34.0, 2.8, 0.4, 4.0, 114.47, 610.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11090'),
    (N'Karnabahar', N'Sebze', 25.0, 1.9, 0.3, 3.0, 79.50, 390.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11135'),
    (N'Pırasa', N'Sebze', 61.0, 1.5, 0.3, 12.4, 79.95, 440.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11246'),
    (N'Taze fasulye', N'Sebze', 31.0, 1.8, 0.2, 4.3, 105.00, 880.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11052'),
    (N'Bezelye', N'Sebze', 81.0, 5.4, 0.4, 8.8, 111.00, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11304'),
    (N'Beyaz lahana', N'Sebze', 25.0, 1.3, 0.1, 3.3, 29.90, 800.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11109'),
    (N'Kırmızı lahana', N'Sebze', 31.0, 1.4, 0.2, 5.3, 44.90, 800.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11112'),
    (N'Mantar', N'Sebze', 22.0, 3.1, 0.3, 2.3, 224.87, 970.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11260'),
    (N'Kereviz', N'Sebze', 42.0, 1.5, 0.3, 7.4, 74.95, 860.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11141'),
    (N'Pancar', N'Sebze', 43.0, 1.6, 0.2, 6.8, 69.90, 670.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11080'),
    (N'Enginar', N'Sebze', 47.0, 3.3, 0.2, 5.1, NULL, NULL, NULL, 0, 1, 1, N'USDA SR28 #11007'),
    (N'Bamya', N'Sebze', 33.0, 1.9, 0.2, 4.3, 326.60, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11278'),
    (N'Semizotu', N'Sebze', 20.0, 2.0, 0.4, 3.4, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #11427'),
    (N'Turp', N'Sebze', 16.0, 0.7, 0.1, 1.8, 59.70, 900.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #11429'),
    (N'Domates salçası', N'Sebze', 82.0, 4.3, 0.5, 14.8, 112.30, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #11546'),
    (N'Elma', N'Meyve', 52.0, 0.3, 0.2, 11.4, 66.22, 900.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09003'),
    (N'Armut', N'Meyve', 57.0, 0.4, 0.1, 12.1, 84.47, 900.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09252'),
    (N'Muz', N'Meyve', 89.0, 1.1, 0.3, 20.2, 102.50, 640.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09040'),
    (N'Portakal', N'Meyve', 47.0, 0.9, 0.1, 9.4, 39.50, 730.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09200'),
    (N'Mandalina', N'Meyve', 53.0, 0.8, 0.3, 11.5, 29.95, 740.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09218'),
    (N'Greyfurt', N'Meyve', 42.0, 0.8, 0.1, 9.1, 44.92, 510.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09112'),
    (N'Limon', N'Meyve', 29.0, 1.1, 0.3, 6.5, 36.95, 530.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09150'),
    (N'Kivi', N'Meyve', 61.0, 1.1, 0.5, 11.7, 99.40, 760.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09148'),
    (N'Çilek', N'Meyve', 32.0, 0.7, 0.3, 5.7, NULL, NULL, NULL, 0, 1, 1, N'USDA SR28 #09316'),
    (N'Üzüm', N'Meyve', 69.0, 0.7, 0.2, 17.2, 66.95, 960.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09132'),
    (N'Karpuz', N'Meyve', 30.0, 0.6, 0.2, 7.1, 9.50, 520.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09326'),
    (N'Kavun', N'Meyve', 28.0, 1.1, 0.1, 5.7, 39.00, 600.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09183'),
    (N'Şeftali', N'Meyve', 39.0, 0.9, 0.3, 8.0, 67.45, 960.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09236'),
    (N'Kayısı', N'Meyve', 48.0, 1.4, 0.4, 9.1, 149.00, 930.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09021'),
    (N'Erik', N'Meyve', 46.0, 0.7, 0.3, 10.0, 99.00, 940.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09279'),
    (N'Kiraz', N'Meyve', 63.0, 1.1, 0.2, 13.9, 198.50, 920.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09070'),
    (N'Vişne', N'Meyve', 50.0, 1.0, 0.3, 10.6, NULL, NULL, NULL, 0, 1, 1, N'USDA SR28 #09063'),
    (N'Nar', N'Meyve', 83.0, 1.7, 1.2, 14.7, 74.47, 560.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09286'),
    (N'Ayva', N'Meyve', 57.0, 0.4, 0.1, 13.4, 69.70, 610.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09296'),
    (N'İncir', N'Meyve', 74.0, 0.8, 0.3, 16.3, NULL, NULL, NULL, 0, 1, 1, N'USDA SR28 #09089'),
    (N'Kuru kayısı', N'Meyve', 241.0, 3.4, 0.5, 55.3, 799.75, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09032'),
    (N'Kuru üzüm', N'Meyve', 299.0, 3.1, 0.5, 75.5, 243.95, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09298'),
    (N'Kuru incir', N'Meyve', 249.0, 3.3, 0.9, 54.1, 580.00, 960.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09094'),
    (N'Hurma', N'Meyve', 282.0, 2.5, 0.4, 67.0, 500.00, 900.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #09087'),
    (N'Zeytinyağı', N'Yağ, zeytin ve yağlı tohum', 884.0, 0.0, 100.0, 0.0, 325.00, 912.9, '2026-12-04', 1, 1, 1, N'USDA SR28 #04053'),
    (N'Ayçiçek yağı', N'Yağ, zeytin ve yağlı tohum', 884.0, 0.0, 100.0, 0.0, 125.00, 921.4, '2026-12-04', 1, 1, 1, N'USDA SR28 #04506'),
    (N'Tereyağı', N'Yağ, zeytin ve yağlı tohum', 717.0, 0.9, 81.1, 0.1, 947.90, 1000.0, '2026-12-04', 1, 1, 0, N'USDA SR28 #01145'),
    (N'Siyah zeytin', N'Yağ, zeytin ve yağlı tohum', 135.0, 1.9, 12.4, 2.2, 278.17, 1000.0, '2026-12-04', 1, 1, 1, N'TürKomp #388'),
    (N'Yeşil zeytin', N'Yağ, zeytin ve yağlı tohum', 143.0, 1.9, 13.6, 1.7, 250.00, 1000.0, '2026-12-04', 1, 1, 1, N'TürKomp #391'),
    (N'Avokado', N'Yağ, zeytin ve yağlı tohum', 167.0, 2.0, 15.4, 1.8, 46.95, 136.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #09038'),
    (N'Ceviz', N'Yağ, zeytin ve yağlı tohum', 654.0, 15.2, 65.2, 7.0, 849.83, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #12155'),
    (N'Badem', N'Yağ, zeytin ve yağlı tohum', 579.0, 21.2, 49.9, 9.1, 999.67, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #12061'),
    (N'Fındık', N'Yağ, zeytin ve yağlı tohum', 628.0, 15.0, 60.8, 7.0, 1033.00, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #12120'),
    (N'Antep fıstığı', N'Yağ, zeytin ve yağlı tohum', 560.0, 20.2, 45.3, 16.6, 1564.75, 530.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #12151'),
    (N'Kaju', N'Yağ, zeytin ve yağlı tohum', 553.0, 18.2, 43.9, 26.9, 1050.77, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #12087'),
    (N'Yer fıstığı', N'Yağ, zeytin ve yağlı tohum', 567.0, 25.8, 49.2, 7.6, 345.00, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16087'),
    (N'Fıstık ezmesi', N'Yağ, zeytin ve yağlı tohum', 598.0, 22.2, 51.4, 17.3, 833.19, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #16398'),
    (N'Tahin', N'Yağ, zeytin ve yağlı tohum', 595.0, 17.0, 53.8, 11.9, 235.02, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #12166'),
    (N'Chia tohumu', N'Yağ, zeytin ve yağlı tohum', 486.0, 16.5, 30.7, 7.7, 338.00, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #12006'),
    (N'Keten tohumu', N'Yağ, zeytin ve yağlı tohum', 534.0, 18.3, 42.2, 1.6, 160.00, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #12220'),
    (N'Kabak çekirdeği', N'Yağ, zeytin ve yağlı tohum', 559.0, 30.2, 49.1, 4.7, 519.60, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #12014'),
    (N'Ay çekirdeği', N'Yağ, zeytin ve yağlı tohum', 584.0, 20.8, 51.5, 11.4, 249.44, 540.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #12036'),
    (N'Susam', N'Yağ, zeytin ve yağlı tohum', 573.0, 17.7, 49.7, 11.6, 266.00, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #12023'),
    (N'Maden suyu', N'İçecek', 0.0, 0.0, 0.0, 0.0, 60.00, 1000.0, '2026-12-04', 1, 1, 1, N'USDA SR28 #14121'),
    (N'Yeşil çay', N'İçecek', 1.0, 0.2, 0.0, 0.0, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #14278'),
    (N'Siyah çay', N'İçecek', 1.0, 0.0, 0.0, 0.3, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #14355'),
    (N'Filtre kahve', N'İçecek', 1.0, 0.1, 0.0, 0.0, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #14209'),
    (N'Bitki çayı', N'İçecek', 1.0, 0.0, 0.0, 0.2, NULL, NULL, NULL, 1, 1, 1, N'USDA SR28 #14381'),
    (N'Portakal suyu', N'İçecek', 45.0, 0.7, 0.2, 10.2, 207.43, 1048.2, '2026-12-04', 0, 1, 1, N'USDA SR28 #09206'),
    (N'Bal', N'Şeker ve tatlılar', 304.0, 0.3, 0.0, 82.2, 506.61, 1000.0, '2026-12-04', 0, 1, 0, N'USDA SR28 #19296'),
    (N'Pekmez', N'Şeker ve tatlılar', 246.0, 0.8, 0.0, 60.6, 237.46, 1000.0, '2026-12-04', 0, 1, 1, N'TürKomp #527'),
    (N'Reçel', N'Şeker ve tatlılar', 278.0, 0.4, 0.1, 67.8, 182.89, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #19297'),
    (N'Bitter çikolata', N'Şeker ve tatlılar', 598.0, 7.8, 42.6, 35.0, 983.33, 1000.0, '2026-12-04', 0, 1, 0, N'USDA SR28 #19904'),
    (N'Toz şeker', N'Şeker ve tatlılar', 387.0, 0.0, 0.0, 100.0, 54.49, 1000.0, '2026-12-04', 0, 1, 1, N'USDA SR28 #19335');

IF EXISTS (SELECT 1 FROM @Besin AS s WHERE NOT EXISTS (SELECT 1 FROM dbo.BesinGrubu AS g WHERE g.Ad = s.Grup))
    THROW 50001, N'Listedeki bir besin grubu veritabanında yok; 02_temel_veri.sql çalışmış olmalı.', 1;

MERGE dbo.Besin AS h
USING (
    SELECT s.*, g.BesinGrubuId
    FROM @Besin AS s
    JOIN dbo.BesinGrubu AS g ON g.Ad = s.Grup
) AS k
ON h.Ad = k.Ad
WHEN MATCHED THEN UPDATE SET
    BesinGrubuId = k.BesinGrubuId, Kcal100 = k.Kcal100, Protein100 = k.Protein100, Yag100 = k.Yag100,
    Karb100 = k.Karb100, PaketFiyat = k.PaketFiyat, PaketGram = k.PaketGram, FiyatTarihi = k.FiyatTarihi,
    KetoUygun = k.KetoUygun, Vejetaryen = k.Vejetaryen, Vegan = k.Vegan, Kaynak = k.Kaynak, Aktif = 1
WHEN NOT MATCHED BY TARGET THEN
    INSERT (Ad, BesinGrubuId, Kcal100, Protein100, Yag100, Karb100, PaketFiyat, PaketGram, FiyatTarihi,
            KetoUygun, Vejetaryen, Vegan, Aktif, Kaynak)
    VALUES (k.Ad, k.BesinGrubuId, k.Kcal100, k.Protein100, k.Yag100, k.Karb100, k.PaketFiyat, k.PaketGram,
            k.FiyatTarihi, k.KetoUygun, k.Vejetaryen, k.Vegan, 1, k.Kaynak);

DECLARE @Olcu TABLE (
    Ad NVARCHAR(100) NOT NULL,
    Birim NVARCHAR(30) NOT NULL,
    Gram DECIMAL(8, 1) NOT NULL,
    PRIMARY KEY (Ad, Birim)
);

INSERT INTO @Olcu (Ad, Birim, Gram)
VALUES
    (N'Yumurta', N'1 adet', 50.0),
    (N'Yumurta', N'1 adet (büyük)', 56.0),
    (N'Ton balığı (konserve)', N'1 yemek kaşığı', 9.1),
    (N'Karides', N'1 adet (orta)', 6.0),
    (N'Midye', N'1 adet (orta)', 16.0),
    (N'Süt (tam yağlı)', N'1 su bardağı', 206.3),
    (N'Süt (tam yağlı)', N'1 yemek kaşığı', 15.0),
    (N'Süt (yarım yağlı)', N'1 su bardağı', 206.3),
    (N'Süt (yarım yağlı)', N'1 yemek kaşığı', 15.0),
    (N'Yoğurt (tam yağlı)', N'1 su bardağı', 207.1),
    (N'Yoğurt (tam yağlı)', N'1 yemek kaşığı', 15.3),
    (N'Yoğurt (az yağlı)', N'1 su bardağı', 207.1),
    (N'Yoğurt (az yağlı)', N'1 yemek kaşığı', 15.3),
    (N'Süzme yoğurt', N'1 yemek kaşığı', 15.3),
    (N'Kefir', N'1 su bardağı', 206.3),
    (N'Ayran', N'1 su bardağı', 206.3),
    (N'Beyaz peynir (tam yağlı)', N'1 kibrit kutusu', 30.0),
    (N'Beyaz peynir (az yağlı)', N'1 kibrit kutusu', 30.0),
    (N'Kaşar peyniri', N'1 kibrit kutusu', 30.0),
    (N'Lor peyniri', N'1 yemek kaşığı', 14.1),
    (N'Lor peyniri', N'1 kibrit kutusu', 30.0),
    (N'Çökelek', N'1 yemek kaşığı', 14.1),
    (N'Çökelek', N'1 kibrit kutusu', 30.0),
    (N'Beyaz ekmek', N'1 ince dilim', 25.0),
    (N'Tam buğday ekmeği', N'1 ince dilim', 25.0),
    (N'Çavdar ekmeği', N'1 ince dilim', 25.0),
    (N'Kepekli ekmek', N'1 ince dilim', 25.0),
    (N'Yulaf ekmeği', N'1 ince dilim', 25.0),
    (N'Simit', N'1 adet', 90.0),
    (N'Yulaf ezmesi', N'1 su bardağı', 68.5),
    (N'Yulaf ezmesi', N'1 yemek kaşığı', 5.1),
    (N'Bulgur', N'1 su bardağı', 118.3),
    (N'Bulgur', N'1 yemek kaşığı', 8.8),
    (N'Pirinç', N'1 su bardağı', 156.4),
    (N'Pirinç', N'1 yemek kaşığı', 11.6),
    (N'Esmer pirinç', N'1 su bardağı', 156.4),
    (N'Esmer pirinç', N'1 yemek kaşığı', 11.6),
    (N'Karabuğday', N'1 su bardağı', 138.6),
    (N'Karabuğday', N'1 yemek kaşığı', 10.3),
    (N'Kinoa', N'1 su bardağı', 143.7),
    (N'Kinoa', N'1 yemek kaşığı', 10.6),
    (N'Kuskus', N'1 su bardağı', 146.2),
    (N'Kuskus', N'1 yemek kaşığı', 10.8),
    (N'Mısır (konserve)', N'1 su bardağı', 138.6),
    (N'Mısır (konserve)', N'1 yemek kaşığı', 10.3),
    (N'Patates', N'1 adet (küçük)', 170.0),
    (N'Patates', N'1 adet (orta)', 213.0),
    (N'Patates', N'1 adet (büyük)', 369.0),
    (N'Tatlı patates', N'1 adet (orta)', 130.0),
    (N'Kırmızı mercimek', N'1 su bardağı', 162.3),
    (N'Kırmızı mercimek', N'1 yemek kaşığı', 12.0),
    (N'Yeşil mercimek', N'1 su bardağı', 162.3),
    (N'Yeşil mercimek', N'1 yemek kaşığı', 12.0),
    (N'Nohut', N'1 su bardağı', 169.1),
    (N'Nohut', N'1 yemek kaşığı', 12.5),
    (N'Kuru fasulye', N'1 su bardağı', 170.8),
    (N'Kuru fasulye', N'1 yemek kaşığı', 12.6),
    (N'Barbunya', N'1 su bardağı', 164.8),
    (N'Barbunya', N'1 yemek kaşığı', 12.2),
    (N'Börülce', N'1 su bardağı', 141.2),
    (N'Börülce', N'1 yemek kaşığı', 10.5),
    (N'Domates', N'1 adet (orta)', 123.0),
    (N'Domates', N'1 adet (büyük)', 182.0),
    (N'Domates', N'1 su bardağı (doğranmış)', 152.2),
    (N'Salatalık', N'1 su bardağı (dilimlenmiş)', 87.9),
    (N'Marul', N'1 adet', 626.0),
    (N'Marul', N'1 su bardağı (doğranmış)', 39.7),
    (N'Kıvırcık', N'1 adet', 360.0),
    (N'Kıvırcık', N'1 su bardağı (doğranmış)', 30.4),
    (N'Roka', N'1 su bardağı', 16.9),
    (N'Maydanoz', N'1 su bardağı (kıyılmış)', 50.7),
    (N'Maydanoz', N'1 yemek kaşığı (kıyılmış)', 3.8),
    (N'Dereotu', N'1 su bardağı', 7.5),
    (N'Taze soğan', N'1 adet (orta)', 15.0),
    (N'Taze soğan', N'1 adet (büyük)', 25.0),
    (N'Kuru soğan', N'1 adet (orta)', 110.0),
    (N'Kuru soğan', N'1 adet (büyük)', 150.0),
    (N'Kuru soğan', N'1 yemek kaşığı (doğranmış)', 10.0),
    (N'Sarımsak', N'1 diş', 3.0),
    (N'Yeşil biber', N'1 su bardağı (doğranmış)', 126.0),
    (N'Kırmızı biber (kapya)', N'1 adet (orta)', 119.0),
    (N'Kırmızı biber (kapya)', N'1 su bardağı (doğranmış)', 126.0),
    (N'Havuç', N'1 adet (orta)', 61.0),
    (N'Havuç', N'1 adet (büyük)', 72.0),
    (N'Havuç', N'1 su bardağı (rendelenmiş)', 93.0),
    (N'Kabak', N'1 adet (küçük)', 118.0),
    (N'Kabak', N'1 adet (orta)', 196.0),
    (N'Patlıcan', N'1 su bardağı (küp)', 69.3),
    (N'Ispanak', N'1 demet', 340.0),
    (N'Ispanak', N'1 su bardağı', 25.4),
    (N'Brokoli', N'1 su bardağı (doğranmış)', 76.9),
    (N'Karnabahar', N'1 adet (orta)', 588.0),
    (N'Karnabahar', N'1 su bardağı (doğranmış)', 90.4),
    (N'Pırasa', N'1 su bardağı', 75.2),
    (N'Taze fasulye', N'1 su bardağı', 84.5),
    (N'Bezelye', N'1 su bardağı', 122.6),
    (N'Bezelye', N'1 yemek kaşığı', 9.1),
    (N'Beyaz lahana', N'1 yaprak', 23.0),
    (N'Beyaz lahana', N'1 su bardağı (doğranmış)', 75.2),
    (N'Kırmızı lahana', N'1 su bardağı (doğranmış)', 75.2),
    (N'Mantar', N'1 adet (orta)', 18.0),
    (N'Mantar', N'1 su bardağı (dilimlenmiş)', 59.2),
    (N'Kereviz', N'1 su bardağı', 131.9),
    (N'Pancar', N'1 adet (küçük)', 82.0),
    (N'Bamya', N'1 su bardağı', 84.5),
    (N'Semizotu', N'1 su bardağı', 36.3),
    (N'Turp', N'1 adet', 4.5),
    (N'Domates salçası', N'1 yemek kaşığı', 16.0),
    (N'Domates salçası', N'1 tatlı kaşığı', 10.7),
    (N'Elma', N'1 adet (küçük)', 149.0),
    (N'Elma', N'1 adet (orta)', 182.0),
    (N'Elma', N'1 adet (büyük)', 223.0),
    (N'Armut', N'1 adet (küçük)', 148.0),
    (N'Armut', N'1 adet (orta)', 178.0),
    (N'Armut', N'1 adet (büyük)', 230.0),
    (N'Muz', N'1 adet (küçük)', 101.0),
    (N'Muz', N'1 adet (orta)', 118.0),
    (N'Muz', N'1 adet (büyük)', 136.0),
    (N'Portakal', N'1 adet (küçük)', 96.0),
    (N'Portakal', N'1 adet (orta)', 131.0),
    (N'Portakal', N'1 adet (büyük)', 184.0),
    (N'Mandalina', N'1 adet (küçük)', 76.0),
    (N'Mandalina', N'1 adet (orta)', 88.0),
    (N'Mandalina', N'1 adet (büyük)', 120.0),
    (N'Greyfurt', N'1/2 adet', 123.0),
    (N'Limon', N'1 adet', 58.0),
    (N'Kivi', N'1 adet', 69.0),
    (N'Çilek', N'1 adet (büyük)', 18.0),
    (N'Çilek', N'1 su bardağı', 121.7),
    (N'Üzüm', N'10 adet', 49.0),
    (N'Üzüm', N'1 su bardağı', 127.6),
    (N'Karpuz', N'1 dilim', 286.0),
    (N'Kavun', N'1 dilim', 164.0),
    (N'Şeftali', N'1 adet (küçük)', 130.0),
    (N'Şeftali', N'1 adet (orta)', 150.0),
    (N'Şeftali', N'1 adet (büyük)', 175.0),
    (N'Kayısı', N'1 adet', 35.0),
    (N'Erik', N'1 su bardağı (dilimlenmiş)', 139.5),
    (N'Kiraz', N'1 adet', 8.2),
    (N'Kiraz', N'1 su bardağı', 130.2),
    (N'Vişne', N'1 su bardağı', 131.0),
    (N'Nar', N'1 adet', 282.0),
    (N'Nar', N'1 su bardağı (taneleri)', 147.1),
    (N'İncir', N'1 adet (küçük)', 40.0),
    (N'İncir', N'1 adet (orta)', 50.0),
    (N'İncir', N'1 adet (büyük)', 64.0),
    (N'Kuru kayısı', N'1 adet', 7.0),
    (N'Kuru üzüm', N'1 yemek kaşığı', 9.1),
    (N'Hurma', N'1 adet', 7.1),
    (N'Zeytinyağı', N'1 yemek kaşığı', 13.5),
    (N'Zeytinyağı', N'1 tatlı kaşığı', 9.0),
    (N'Zeytinyağı', N'1 çay kaşığı', 4.5),
    (N'Ayçiçek yağı', N'1 yemek kaşığı', 13.6),
    (N'Ayçiçek yağı', N'1 tatlı kaşığı', 9.0),
    (N'Ayçiçek yağı', N'1 çay kaşığı', 4.5),
    (N'Tereyağı', N'1 yemek kaşığı', 14.2),
    (N'Tereyağı', N'1 tatlı kaşığı', 9.5),
    (N'Tereyağı', N'1 çay kaşığı', 4.7),
    (N'Siyah zeytin', N'1 adet', 4.4),
    (N'Yeşil zeytin', N'1 adet', 2.7),
    (N'Avokado', N'1 adet', 136.0),
    (N'Ceviz', N'1 adet (2 yarım)', 4.1),
    (N'Badem', N'10 adet', 12.0),
    (N'Fındık', N'10 adet', 14.0),
    (N'Antep fıstığı', N'10 adet', 7.0),
    (N'Yer fıstığı', N'1 su bardağı', 123.4),
    (N'Yer fıstığı', N'1 yemek kaşığı', 9.1),
    (N'Fıstık ezmesi', N'1 yemek kaşığı', 16.0),
    (N'Fıstık ezmesi', N'1 tatlı kaşığı', 10.7),
    (N'Tahin', N'1 yemek kaşığı', 15.0),
    (N'Tahin', N'1 tatlı kaşığı', 10.0),
    (N'Keten tohumu', N'1 yemek kaşığı', 10.3),
    (N'Keten tohumu', N'1 tatlı kaşığı', 6.8),
    (N'Keten tohumu', N'1 çay kaşığı', 3.4),
    (N'Kabak çekirdeği', N'1 yemek kaşığı', 8.1),
    (N'Ay çekirdeği', N'1 yemek kaşığı', 8.8),
    (N'Susam', N'1 yemek kaşığı', 9.0),
    (N'Susam', N'1 tatlı kaşığı', 6.0),
    (N'Maden suyu', N'1 şişe (200 ml)', 200.0),
    (N'Yeşil çay', N'1 su bardağı', 207.1),
    (N'Siyah çay', N'1 su bardağı', 200.3),
    (N'Filtre kahve', N'1 su bardağı', 200.3),
    (N'Bitki çayı', N'1 su bardağı', 200.3),
    (N'Portakal suyu', N'1 su bardağı', 209.6),
    (N'Bal', N'1 yemek kaşığı', 21.0),
    (N'Bal', N'1 tatlı kaşığı', 14.1),
    (N'Bal', N'1 çay kaşığı', 7.1),
    (N'Pekmez', N'1 yemek kaşığı', 20.0),
    (N'Pekmez', N'1 tatlı kaşığı', 13.3),
    (N'Reçel', N'1 yemek kaşığı', 20.0),
    (N'Reçel', N'1 tatlı kaşığı', 13.3),
    (N'Toz şeker', N'1 yemek kaşığı', 12.6),
    (N'Toz şeker', N'1 tatlı kaşığı', 8.4),
    (N'Toz şeker', N'1 çay kaşığı', 4.2);

-- Listede olmayan eski ölçüler silinir (yalnızca bu dosyadaki besinler için).
DELETE o
FROM dbo.BesinOlcu AS o
JOIN dbo.Besin AS b ON b.BesinId = o.BesinId
JOIN @Besin AS s ON s.Ad = b.Ad
WHERE NOT EXISTS (SELECT 1 FROM @Olcu AS x WHERE x.Ad = b.Ad AND x.Birim = o.Birim);

MERGE dbo.BesinOlcu AS h
USING (
    SELECT b.BesinId, x.Birim, x.Gram
    FROM @Olcu AS x
    JOIN dbo.Besin AS b ON b.Ad = x.Ad
) AS k
ON h.BesinId = k.BesinId AND h.Birim = k.Birim
WHEN MATCHED AND h.Gram <> k.Gram THEN UPDATE SET Gram = k.Gram
WHEN NOT MATCHED BY TARGET THEN INSERT (BesinId, Birim, Gram) VALUES (k.BesinId, k.Birim, k.Gram);

DECLARE @Alerjen TABLE (
    Ad NVARCHAR(100) NOT NULL,
    Alerjen NVARCHAR(60) NOT NULL,
    PRIMARY KEY (Ad, Alerjen)
);

INSERT INTO @Alerjen (Ad, Alerjen)
VALUES
    (N'Yumurta', N'Yumurta'),
    (N'Somon', N'Balık'),
    (N'Levrek', N'Balık'),
    (N'Çipura', N'Balık'),
    (N'Hamsi', N'Balık'),
    (N'Uskumru', N'Balık'),
    (N'Ton balığı (konserve)', N'Balık'),
    (N'Karides', N'Kabuklu deniz ürünleri'),
    (N'Kalamar', N'Yumuşakçalar'),
    (N'Midye', N'Yumuşakçalar'),
    (N'Süt (tam yağlı)', N'Süt'),
    (N'Süt (yarım yağlı)', N'Süt'),
    (N'Yoğurt (tam yağlı)', N'Süt'),
    (N'Yoğurt (az yağlı)', N'Süt'),
    (N'Süzme yoğurt', N'Süt'),
    (N'Kefir', N'Süt'),
    (N'Ayran', N'Süt'),
    (N'Beyaz peynir (tam yağlı)', N'Süt'),
    (N'Beyaz peynir (az yağlı)', N'Süt'),
    (N'Kaşar peyniri', N'Süt'),
    (N'Lor peyniri', N'Süt'),
    (N'Çökelek', N'Süt'),
    (N'Beyaz ekmek', N'Gluten'),
    (N'Tam buğday ekmeği', N'Gluten'),
    (N'Çavdar ekmeği', N'Gluten'),
    (N'Kepekli ekmek', N'Gluten'),
    (N'Yulaf ekmeği', N'Gluten'),
    (N'Simit', N'Gluten'),
    (N'Simit', N'Susam'),
    (N'Lavaş', N'Gluten'),
    (N'Yulaf ezmesi', N'Gluten'),
    (N'Bulgur', N'Gluten'),
    (N'Makarna', N'Gluten'),
    (N'Tam buğday makarna', N'Gluten'),
    (N'Kuskus', N'Gluten'),
    (N'Kereviz', N'Kereviz'),
    (N'Kuru kayısı', N'Sülfit'),
    (N'Tereyağı', N'Süt'),
    (N'Ceviz', N'Sert kabuklu meyveler'),
    (N'Badem', N'Sert kabuklu meyveler'),
    (N'Fındık', N'Sert kabuklu meyveler'),
    (N'Antep fıstığı', N'Sert kabuklu meyveler'),
    (N'Kaju', N'Sert kabuklu meyveler'),
    (N'Yer fıstığı', N'Yer fıstığı'),
    (N'Fıstık ezmesi', N'Yer fıstığı'),
    (N'Tahin', N'Susam'),
    (N'Susam', N'Susam'),
    (N'Bitter çikolata', N'Süt'),
    (N'Bitter çikolata', N'Soya'),
    (N'Bitter çikolata', N'Sert kabuklu meyveler');

IF EXISTS (SELECT 1 FROM @Alerjen AS x WHERE NOT EXISTS (SELECT 1 FROM dbo.Alerjen AS a WHERE a.Ad = x.Alerjen))
    THROW 50002, N'Listedeki bir alerjen veritabanında yok; 02_temel_veri.sql çalışmış olmalı.', 1;

DELETE ba
FROM dbo.BesinAlerjen AS ba
JOIN dbo.Besin AS b ON b.BesinId = ba.BesinId
JOIN @Besin AS s ON s.Ad = b.Ad
JOIN dbo.Alerjen AS a ON a.AlerjenId = ba.AlerjenId
WHERE NOT EXISTS (SELECT 1 FROM @Alerjen AS x WHERE x.Ad = b.Ad AND x.Alerjen = a.Ad);

INSERT INTO dbo.BesinAlerjen (BesinId, AlerjenId)
SELECT b.BesinId, a.AlerjenId
FROM @Alerjen AS x
JOIN dbo.Besin AS b ON b.Ad = x.Ad
JOIN dbo.Alerjen AS a ON a.Ad = x.Alerjen
WHERE NOT EXISTS (SELECT 1 FROM dbo.BesinAlerjen AS ba WHERE ba.BesinId = b.BesinId AND ba.AlerjenId = a.AlerjenId);

COMMIT TRANSACTION;
GO

-- Güvenlik kontrolü durdurduysa oturumu normale döndürür.
SET NOEXEC OFF;
GO

-- Kontrol: sonuç en az 140 besin, 123 fiyatlı besin, 194 ölçü ve 50 alerjen bağı göstermeli.
IF COL_LENGTH(N'dbo.Besin', N'Kaynak') IS NOT NULL
    EXEC (N'SELECT
        (SELECT COUNT(*) FROM dbo.Besin WHERE Kaynak IS NOT NULL) AS Besin,
        (SELECT COUNT(*) FROM dbo.Besin WHERE Kaynak IS NOT NULL AND PaketFiyat IS NOT NULL) AS FiyatliBesin,
        (SELECT COUNT(*) FROM dbo.BesinOlcu) AS Olcu,
        (SELECT COUNT(*) FROM dbo.BesinAlerjen) AS AlerjenBagi;');
GO

/*
    Geri almak gerekirse (kullanıcıların sevmediği besin seçimleri de silinir; diyet listesi ve
    plan kalemleri besinlere bağlandıktan sonra önce onlar silinmelidir):

    DELETE FROM dbo.KullaniciSevmedigi;
    DELETE FROM dbo.Besin;
    DELETE FROM dbo.BesinGrubu WHERE Ad = N'Şeker ve tatlılar';
    ALTER TABLE dbo.Besin DROP COLUMN IF EXISTS Kaynak;
*/
