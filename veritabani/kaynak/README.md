# Besin veritabanının kaynakları

`04_besinler.sql` bu klasördeki verilerden `besinler_uret.py` ile üretilir. SQL dosyası elle düzenlenmez:
besin eklemek ya da değiştirmek için `besinler_uret.py` içindeki `BESINLER` listesi düzenlenir ve script yeniden çalıştırılır.

```
python veritabani/kaynak/besinler_uret.py
```

| Dosya | İçerik |
|---|---|
| `besinler_uret.py` | Besin listesi (ad, grup, kaynak kaydı, ev ölçüleri, alerjenler, etiketler) ve SQL/CSV üretimi |
| `turkomp.json` | Kullanılan 26 TürKomp kaydının değerleri (4 Aralık 2026'da siteden alındı) |
| `usda_sr28.json` | Kullanılan USDA kayıtlarının besin değerleri, atık oranları ve ev ölçüleri |
| `fiyatlar_2026-12-04.json` | marketfiyati.org.tr'den toplanan fiyatların ortancaları |
| `besinler.csv` | Sonuç tablosu (Excel'de açılır): değerler, fiyatlar, kaynaklar, notlar |

## Besin değerleri

Değerler 100 g yenilebilir kısım içindir. İki kaynak var:

- **TürKomp** (Ulusal Gıda Kompozisyon Veri Tabanı): Türkiye'ye özgü ya da Türkiye'deki ürünü farklı olan
  26 besin: ekmekler, beyaz peynir, kaşar, çökelek, süt, yoğurt, süzme yoğurt, kefir, ayran, bulgur, simit,
  lavaş, leblebi, pekmez, zeytin, levrek, çipura, hamsi.
- **USDA SR Legacy (SR28)**: diğer besinler (sebze, meyve, et, kurubaklagil, yağlı tohumlar...).
  TürKomp'ta lor yok; lor için en yakın karşılık olan az yağlı (%2) cottage peyniri kullanıldı.

Karbonhidrat **lif hariç** yazılır (Türkiye'deki etiketlerdeki gibi). TürKomp bu şekilde verir;
USDA'nın "farktan karbonhidrat" değerinden diyet lifi çıkarıldı.

## Fiyatlar

- Kaynak: [marketfiyati.org.tr](https://marketfiyati.org.tr) (Ticaret Bakanlığı ve TÜBİTAK), 4 Aralık 2026.
  Konum Düzce; her zincirde ürünü satan en yakın şubenin fiyatı gelir.
- Her besin için ilgili ürünler başlık ve kategoriye göre süzüldü (örneğin "domates" aramasında salça elendi;
  süt ve yoğurtta 1 litre / 1 kg'dan küçük paketler alınmadı). Her market teklifinin birim fiyatı
  (₺/kg, ₺/L ya da ₺/adet) alındı ve **ortancası** kullanıldı. Teklif ve ürün sayıları JSON'da ve CSV'de var.
- **Kaynağı olmayan fiyat yazılmadı**, boş bırakıldı (17 besin): uskumru, çökelek, yulaf ekmeği, esmer pirinç,
  roka, maydanoz, dereotu, taze soğan (yalnız "demet" fiyatı var, gramı yok), enginar, semizotu, çilek, vişne,
  taze incir (bu tarihte satılmıyor), çaylar ve kahve (kuru ürünün fiyatı demlenmiş içeceğe çevrilemez).
- Beyaz ekmeğin marketlerde gramajı yazılı ürünü yok; Türkiye Fırıncılar Federasyonu'nun Düzce dahil 11 ilde
  1 Nisan 2026'dan beri geçerli tarifesi kullanıldı: 200 g ekmek 17,50 TL (Bloomberg HT haberi).

### Paket ve yenilebilir gram

`PaketFiyat / PaketGram` bir gram besinin fiyatıdır. **PaketGram yenilebilir gramdır**, çünkü plandaki
miktarlar (ve besin değerleri) yenilebilir kısım üzerindendir:

- Kilo ya da litreyle satılanlarda paket 1 kg (1 L) kabul edilir; USDA'daki atık oranı düşülür.
  Örnek: muzun %36'sı kabuk, 1 kg muz için PaketGram = 640.
- Litre ağırlığa USDA ölçü tablosundaki yoğunlukla çevrilir (1 L süt = 1031 g, 1 L zeytinyağı = 913 g).
- Satın alınan hali USDA kaydından farklı olanlarda atık elle verildi: iç ceviz/badem/fındık, iç kabak çekirdeği,
  dondurulmuş bezelye ve bamya, kemiksiz hindi için %0; kabuklu satılan Antep fıstığı (%47) ve ay çekirdeği (%46)
  için USDA'nın kabuk oranı; bütün satılan levrek ve çipura için USDA'daki tek bütün balık kaydının
  (alabalık, %53) oranı. Temizlenmiş hamside kılçık payı hesaba katılmadı.
- Adetle satılanlarda bir adetin yenilebilir gramı kullanılır: yumurta 50 g (paket 10'lu), marul 626 g,
  kıvırcık 360 g, avokado 136 g (USDA ölçü tablosu).
- Konserve ton balığı ve mısırda fiyat net ağırlık (yağı/suyu dahil) üzerindendir; değerler süzülmüş ürünündür.

## Ev ölçüleri

- Gramlar USDA ölçü tablosundan (WEIGHT) gelir. ABD "cup" ölçüsü (236,6 ml) 200 ml'lik **su bardağına**
  çevrilir; 1 yemek kaşığı = 1 tbsp, 1 çay kaşığı = 1 tsp, 1 tatlı kaşığı = 2 çay kaşığı.
- TürKomp besinlerinde aynı türden USDA kaydının yoğunluğu kullanıldı (süt, yoğurt, bulgur, zeytin, pekmez için melas).
- Türkiye'deki diyet listelerinin ölçüleri: 1 kibrit kutusu peynir = 30 g, 1 ince dilim ekmek = 25 g.
  1 adet simit = 90 g (marketfiyati.org.tr'deki "Simit 90 Gr" ürünü).
- ABD boylarıyla Türkiye'deki boyları çok farklı olanlara (salatalık, sivri biber, patlıcan, erik, ayva) adet ölçüsü verilmedi.

## Etiketler

- **Vejetaryen**: et, tavuk, balık ve deniz ürünü olmayanlar. **Vegan**: ayrıca süt ürünü, yumurta ve bal olmayanlar
  (bitter çikolata, süt içerebileceği için vegan sayılmadı).
- **Keto**: keto listelerinde serbest geçen besinler: et, balık, yumurta, tam yağlı peynir ve süzme yoğurt,
  yağlar, zeytin, avokado, ceviz/badem/fındık, chia, keten ve kabak çekirdeği, 100 g'ında lif hariç
  karbonhidratı yaklaşık 5 g'ı geçmeyen sebzeler ve şekersiz içecekler.
- **Alerjenler** 02'deki 14 alerjen grubuna bağlanır. İşlenmiş üründe "içerebilir" uyarısı yaygın olan
  alerjen de işaretlendi (bitter çikolatada süt, soya, fındık). Kükürtlü kuru kayısıda sülfit var.

## Kullanım koşulları

- USDA verisi kamu malıdır.
- TürKomp verisi ticari olmayan kullanımda kaynak gösterilerek kullanılabilir; ticari kullanım ücretli
  lisansa tabidir ([veri kullanım koşulları](https://turkomp.tarimorman.gov.tr/useofdata)). Uygulama ticari
  hale gelirse lisans alınmalı ya da bu 26 besinin değerleri değiştirilmelidir.
  Atıf: *TürKomp, Ulusal Gıda Kompozisyon Veri Tabanı, versiyon 1.0, https://turkomp.tarimorman.gov.tr/*
- Fiyatlar marketfiyati.org.tr'den alınmıştır; uygulamada fiyat tarihiyle birlikte gösterilir.

## Fiyatları güncellemek

1. marketfiyati.org.tr'den aynı yöntemle yeni ortancaları toplayıp yeni tarihli bir JSON yaz
   (`fiyatlar_YYYY-AA-GG.json`) ve `besinler_uret.py` içindeki `FIYATLAR` yolunu değiştir.
2. `python veritabani/kaynak/besinler_uret.py`
3. `04_besinler.sql`'i iki veritabanında yeniden çalıştır. Kullanıcı seçimleri korunur.
