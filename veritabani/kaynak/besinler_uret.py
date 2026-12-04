"""DiyetBütçem besin veritabanını üretir: 04_besinler.sql ve besinler.csv.

Kaynaklar (ayrıntı için veritabani/kaynak/README.md):
  - Besin değerleri: USDA FoodData Central, SR Legacy (SR28; kamu malı) ve
    TürKomp, Ulusal Gıda Kompozisyon Veri Tabanı (turkomp.json).
  - Fiyatlar: marketfiyati.org.tr (fiyatlar_2026-12-04.json). Kaynağı olmayan fiyat boş kalır.

Çalıştırma:
  python besinler_uret.py              # usda_sr28.json önbelleğini kullanır
  python besinler_uret.py /yol/sr28    # SR28 ASCII dosyalarından önbelleği yeniden kurar

Bu dosyadaki besin listesi elle düzenlenir; 04_besinler.sql ve besinler.csv elle düzenlenmez.
"""

from __future__ import annotations

import csv
import json
import sys
from dataclasses import dataclass, field
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

KOK = Path(__file__).resolve().parent
SQL_DOSYASI = KOK.parent / '04_besinler.sql'
CSV_DOSYASI = KOK / 'besinler.csv'
USDA_ONBELLEK = KOK / 'usda_sr28.json'
TURKOMP = KOK / 'turkomp.json'
FIYATLAR = KOK / 'fiyatlar_2026-12-04.json'

YENI_GRUP = 'Şeker ve tatlılar'

# ABD ölçü kabı (cup) 236,6 ml; Türk su bardağı 200 ml kabul edilir.
SU_BARDAGI = 200 / 236.6

# Parça başına fiyatı grama çevirmek ya da hacmi ağırlığa çevirmek için kullanılan USDA kayıtları
# ve TürKomp besinlerinin ev ölçüleri için yoğunluğu ödünç alınan USDA kayıtları da önbelleğe girer.
EK_USDA = ['01077', '01116', '09193', '09195', '15274', '19304']


@dataclass
class Besin:
    ad: str
    grup: str
    kaynak: tuple  # ('USDA', '01123') ya da ('TürKomp', '126')
    fiyat: str | None = '='  # fiyatlar dosyasındaki anahtar; '=' besin adı demektir, None fiyat yok
    atik: float | None = None  # satın alınan ağırlıkta yenmeyen pay (0-1); None ise USDA değeri
    atik_not: str = ''
    yogunluk: float | None = None  # g/ml, litreyle satılanlar için
    adet_gram: float | None = None  # adetle satılanlarda bir adetin yenilebilir gramı
    paket_adet: int = 1  # adetle satılanlarda paket büyüklüğü
    olcu: list = field(default_factory=list)  # (birim, gram)
    alerjen: list = field(default_factory=list)
    keto: bool = False
    vej: bool = True
    vegan: bool = True
    not_: str = ''


def u(ndb):
    return ('USDA', ndb)


def t(no):
    return ('TürKomp', str(no))


ET = 'Et, tavuk, balık ve yumurta'
SUT = 'Süt ve yoğurt'
PEYNIR = 'Peynir'
TAHIL = 'Tahıl ve ekmek'
BAKLA = 'Kurubaklagil'
SEBZE = 'Sebze'
MEYVE = 'Meyve'
YAG = 'Yağ, zeytin ve yağlı tohum'
ICECEK = 'İçecek'
SEKER = YENI_GRUP

HAYVANSAL = dict(vej=False, vegan=False)
SUT_URUNU = dict(vegan=False)

# Ev ölçülerinin gramları USDA'nın ölçü tablosundan (WEIGHT) gelir; ABD "cup" ölçüsü 200 ml'lik
# su bardağına çevrilir. "Kibrit kutusu" (30 g) ve "ince dilim ekmek" (25 g) Türkiye'deki diyet
# listelerinde kullanılan ölçülerdir. Ayrıntı: README.md.
BESINLER = [
    # --- Et, tavuk, balık ve yumurta ---
    Besin('Yumurta', ET, u('01123'), adet_gram=50, paket_adet=10, alerjen=['Yumurta'], keto=True, vegan=False,
          olcu=[('1 adet', 50), ('1 adet (büyük)', 56)],
          not_='Adet fiyatı, bir yumurtanın kabuksuz 50 g geldiği kabulüyle (USDA "large") grama çevrildi.'),
    Besin('Tavuk göğsü', ET, u('05062'), keto=True, **HAYVANSAL),
    Besin('Tavuk but (kemiksiz)', ET, u('05096'), fiyat='Tavuk but', keto=True, **HAYVANSAL,
          atik_not='USDA: deri ve ayrılabilir yağ'),
    Besin('Hindi göğsü', ET, u('05219'), atik=0, atik_not='kemiksiz fileto', keto=True, **HAYVANSAL),
    Besin('Dana kıyma (az yağlı)', ET, u('23562'), keto=True, **HAYVANSAL),
    Besin('Dana kıyma', ET, u('23572'), keto=True, **HAYVANSAL),
    Besin('Dana kuşbaşı', ET, u('23354'), keto=True, **HAYVANSAL),
    Besin('Kuzu kuşbaşı', ET, u('17059'), keto=True, **HAYVANSAL),
    Besin('Somon', ET, u('15236'), alerjen=['Balık'], keto=True, **HAYVANSAL),
    Besin('Levrek', ET, t(85), atik=0.53, atik_not='bütün balık; USDA 15274 (alabalık, bütün) oranı',
          alerjen=['Balık'], keto=True, **HAYVANSAL),
    Besin('Çipura', ET, t(511), atik=0.53, atik_not='bütün balık; USDA 15274 (alabalık, bütün) oranı',
          alerjen=['Balık'], keto=True, **HAYVANSAL),
    Besin('Hamsi', ET, t(81), atik=0, atik_not='temizlenmiş hamsi; kılçık payı hesaba katılmadı',
          alerjen=['Balık'], keto=True, **HAYVANSAL),
    Besin('Uskumru', ET, u('15046'), fiyat=None, alerjen=['Balık'], keto=True, **HAYVANSAL),
    Besin('Ton balığı (konserve)', ET, u('15119'), fiyat='Ton balığı (yağlı)', alerjen=['Balık'], keto=True,
          **HAYVANSAL, olcu=[('1 yemek kaşığı', 146 / 16)],
          not_='Değerler yağı süzülmüş ton balığı içindir; fiyat konservenin net ağırlığı (yağ dahil) üzerindendir.'),
    Besin('Karides', ET, u('15149'), alerjen=['Kabuklu deniz ürünleri'], keto=True, **HAYVANSAL,
          olcu=[('1 adet (orta)', 6)]),
    Besin('Kalamar', ET, u('15175'), alerjen=['Yumuşakçalar'], keto=True, **HAYVANSAL),
    Besin('Midye', ET, u('15164'), alerjen=['Yumuşakçalar'], keto=True, **HAYVANSAL,
          olcu=[('1 adet (orta)', 16)]),

    # --- Süt ve yoğurt ---
    Besin('Süt (tam yağlı)', SUT, t(16), yogunluk=244 / 236.6, alerjen=['Süt'], **SUT_URUNU,
          olcu=[('1 su bardağı', 244 * SU_BARDAGI), ('1 yemek kaşığı', 15)]),
    Besin('Süt (yarım yağlı)', SUT, t(19), yogunluk=244 / 236.6, alerjen=['Süt'], **SUT_URUNU,
          olcu=[('1 su bardağı', 244 * SU_BARDAGI), ('1 yemek kaşığı', 15)]),
    Besin('Yoğurt (tam yağlı)', SUT, t(4), alerjen=['Süt'], keto=True, **SUT_URUNU,
          olcu=[('1 su bardağı', 245 * SU_BARDAGI), ('1 yemek kaşığı', 245 / 16)]),
    Besin('Yoğurt (az yağlı)', SUT, t(3), alerjen=['Süt'], **SUT_URUNU,
          olcu=[('1 su bardağı', 245 * SU_BARDAGI), ('1 yemek kaşığı', 245 / 16)]),
    Besin('Süzme yoğurt', SUT, t(642), alerjen=['Süt'], keto=True, **SUT_URUNU,
          olcu=[('1 yemek kaşığı', 245 / 16)]),
    Besin('Kefir', SUT, t(464), yogunluk=244 / 236.6, alerjen=['Süt'], **SUT_URUNU,
          olcu=[('1 su bardağı', 244 * SU_BARDAGI)]),
    Besin('Ayran', SUT, t(700), yogunluk=244 / 236.6, alerjen=['Süt'], **SUT_URUNU,
          olcu=[('1 su bardağı', 244 * SU_BARDAGI)]),

    # --- Peynir ---
    Besin('Beyaz peynir (tam yağlı)', PEYNIR, t(8), alerjen=['Süt'], keto=True, **SUT_URUNU,
          olcu=[('1 kibrit kutusu', 30)]),
    Besin('Beyaz peynir (az yağlı)', PEYNIR, t(7), alerjen=['Süt'], **SUT_URUNU,
          olcu=[('1 kibrit kutusu', 30)]),
    Besin('Kaşar peyniri', PEYNIR, t(11), alerjen=['Süt'], keto=True, **SUT_URUNU,
          olcu=[('1 kibrit kutusu', 30)]),
    Besin('Lor peyniri', PEYNIR, u('01015'), alerjen=['Süt'], keto=True, **SUT_URUNU,
          olcu=[('1 yemek kaşığı', 226 / 16), ('1 kibrit kutusu', 30)],
          not_='TürKomp\'ta lor yok; değerler en yakın karşılık olan az yağlı (%2) cottage peynirinindir.'),
    Besin('Çökelek', PEYNIR, t(552), fiyat=None, alerjen=['Süt'], keto=True, **SUT_URUNU,
          olcu=[('1 yemek kaşığı', 226 / 16), ('1 kibrit kutusu', 30)]),

    # --- Tahıl ve ekmek ---
    Besin('Beyaz ekmek', TAHIL, t(126), fiyat='tarife:ekmek', alerjen=['Gluten'], olcu=[('1 ince dilim', 25)]),
    Besin('Tam buğday ekmeği', TAHIL, t(128), alerjen=['Gluten'], olcu=[('1 ince dilim', 25)]),
    Besin('Çavdar ekmeği', TAHIL, t(124), alerjen=['Gluten'], olcu=[('1 ince dilim', 25)]),
    Besin('Kepekli ekmek', TAHIL, t(127), alerjen=['Gluten'], olcu=[('1 ince dilim', 25)]),
    Besin('Yulaf ekmeği', TAHIL, t(150), fiyat=None, alerjen=['Gluten'], olcu=[('1 ince dilim', 25)]),
    Besin('Simit', TAHIL, t(623), alerjen=['Gluten', 'Susam'], olcu=[('1 adet', 90)],
          not_='1 adet simit 90 g: marketfiyati.org.tr\'deki "Simit 90 Gr" ürünü.'),
    Besin('Lavaş', TAHIL, t(678), alerjen=['Gluten']),
    Besin('Yulaf ezmesi', TAHIL, u('08120'), alerjen=['Gluten'],
          olcu=[('1 su bardağı', 81 * SU_BARDAGI), ('1 yemek kaşığı', 81 / 16)]),
    Besin('Bulgur', TAHIL, t(460), alerjen=['Gluten'],
          olcu=[('1 su bardağı', 140 * SU_BARDAGI), ('1 yemek kaşığı', 140 / 16)]),
    Besin('Pirinç', TAHIL, u('20044'), olcu=[('1 su bardağı', 185 * SU_BARDAGI), ('1 yemek kaşığı', 185 / 16)]),
    Besin('Esmer pirinç', TAHIL, u('20036'), fiyat=None,
          olcu=[('1 su bardağı', 185 * SU_BARDAGI), ('1 yemek kaşığı', 185 / 16)]),
    Besin('Makarna', TAHIL, u('20120'), alerjen=['Gluten']),
    Besin('Tam buğday makarna', TAHIL, u('20124'), alerjen=['Gluten']),
    Besin('Karabuğday', TAHIL, u('20009'), olcu=[('1 su bardağı', 164 * SU_BARDAGI), ('1 yemek kaşığı', 164 / 16)]),
    Besin('Kinoa', TAHIL, u('20035'), olcu=[('1 su bardağı', 170 * SU_BARDAGI), ('1 yemek kaşığı', 170 / 16)]),
    Besin('Kuskus', TAHIL, u('20028'), alerjen=['Gluten'],
          olcu=[('1 su bardağı', 173 * SU_BARDAGI), ('1 yemek kaşığı', 173 / 16)]),
    Besin('Mısır (konserve)', TAHIL, u('11172'), olcu=[('1 su bardağı', 164 * SU_BARDAGI), ('1 yemek kaşığı', 164 / 16)],
          not_='Değerler suyu süzülmüş mısır içindir; fiyat net ağırlık (su dahil) üzerindendir.'),
    Besin('Patates', TAHIL, u('11352'),
          olcu=[('1 adet (küçük)', 170), ('1 adet (orta)', 213), ('1 adet (büyük)', 369)]),
    Besin('Tatlı patates', TAHIL, u('11507'), olcu=[('1 adet (orta)', 130)]),

    # --- Kurubaklagil ---
    Besin('Kırmızı mercimek', BAKLA, u('16144'), olcu=[('1 su bardağı', 192 * SU_BARDAGI), ('1 yemek kaşığı', 12)]),
    Besin('Yeşil mercimek', BAKLA, u('16069'), olcu=[('1 su bardağı', 192 * SU_BARDAGI), ('1 yemek kaşığı', 12)]),
    Besin('Nohut', BAKLA, u('16056'), olcu=[('1 su bardağı', 200 * SU_BARDAGI), ('1 yemek kaşığı', 12.5)]),
    Besin('Kuru fasulye', BAKLA, u('16049'), olcu=[('1 su bardağı', 202 * SU_BARDAGI), ('1 yemek kaşığı', 12.6)]),
    Besin('Barbunya', BAKLA, u('16019'), olcu=[('1 su bardağı', 195 * SU_BARDAGI), ('1 yemek kaşığı', 195 / 16)]),
    Besin('Börülce', BAKLA, u('16062'), olcu=[('1 su bardağı', 167 * SU_BARDAGI), ('1 yemek kaşığı', 10.5)]),
    Besin('Leblebi', BAKLA, t(499)),

    # --- Sebze ---
    Besin('Domates', SEBZE, u('11529'), keto=True,
          olcu=[('1 adet (orta)', 123), ('1 adet (büyük)', 182), ('1 su bardağı (doğranmış)', 180 * SU_BARDAGI)]),
    Besin('Salatalık', SEBZE, u('11205'), keto=True, olcu=[('1 su bardağı (dilimlenmiş)', 104 * SU_BARDAGI)]),
    Besin('Marul', SEBZE, u('11251'), adet_gram=626, keto=True,
          olcu=[('1 adet', 626), ('1 su bardağı (doğranmış)', 47 * SU_BARDAGI)]),
    Besin('Kıvırcık', SEBZE, u('11253'), adet_gram=360, keto=True,
          olcu=[('1 adet', 360), ('1 su bardağı (doğranmış)', 36 * SU_BARDAGI)]),
    Besin('Roka', SEBZE, u('11959'), fiyat=None, keto=True, olcu=[('1 su bardağı', 20 * SU_BARDAGI)]),
    Besin('Maydanoz', SEBZE, u('11297'), fiyat=None, keto=True,
          olcu=[('1 su bardağı (kıyılmış)', 60 * SU_BARDAGI), ('1 yemek kaşığı (kıyılmış)', 3.8)]),
    Besin('Dereotu', SEBZE, u('02045'), fiyat=None, keto=True, olcu=[('1 su bardağı', 8.9 * SU_BARDAGI)]),
    Besin('Taze soğan', SEBZE, u('11291'), fiyat=None, keto=True, olcu=[('1 adet (orta)', 15), ('1 adet (büyük)', 25)]),
    Besin('Kuru soğan', SEBZE, u('11282'),
          olcu=[('1 adet (orta)', 110), ('1 adet (büyük)', 150), ('1 yemek kaşığı (doğranmış)', 10)]),
    Besin('Sarımsak', SEBZE, u('11215'), olcu=[('1 diş', 3)]),
    Besin('Yeşil biber', SEBZE, u('11333'), keto=True, olcu=[('1 su bardağı (doğranmış)', 149 * SU_BARDAGI)]),
    Besin('Kırmızı biber (kapya)', SEBZE, u('11821'), keto=True,
          olcu=[('1 adet (orta)', 119), ('1 su bardağı (doğranmış)', 149 * SU_BARDAGI)]),
    Besin('Havuç', SEBZE, u('11124'),
          olcu=[('1 adet (orta)', 61), ('1 adet (büyük)', 72), ('1 su bardağı (rendelenmiş)', 110 * SU_BARDAGI)]),
    Besin('Kabak', SEBZE, u('11477'), keto=True, olcu=[('1 adet (küçük)', 118), ('1 adet (orta)', 196)]),
    Besin('Patlıcan', SEBZE, u('11209'), keto=True, olcu=[('1 su bardağı (küp)', 82 * SU_BARDAGI)]),
    Besin('Ispanak', SEBZE, u('11457'), keto=True, olcu=[('1 demet', 340), ('1 su bardağı', 30 * SU_BARDAGI)]),
    Besin('Brokoli', SEBZE, u('11090'), keto=True, olcu=[('1 su bardağı (doğranmış)', 91 * SU_BARDAGI)]),
    Besin('Karnabahar', SEBZE, u('11135'), keto=True,
          olcu=[('1 adet (orta)', 588), ('1 su bardağı (doğranmış)', 107 * SU_BARDAGI)]),
    Besin('Pırasa', SEBZE, u('11246'), olcu=[('1 su bardağı', 89 * SU_BARDAGI)]),
    Besin('Taze fasulye', SEBZE, u('11052'), keto=True, olcu=[('1 su bardağı', 100 * SU_BARDAGI)]),
    Besin('Bezelye', SEBZE, u('11304'), atik=0, atik_not='dondurulmuş, kabuksuz',
          olcu=[('1 su bardağı', 145 * SU_BARDAGI), ('1 yemek kaşığı', 145 / 16)]),
    Besin('Beyaz lahana', SEBZE, u('11109'), keto=True,
          olcu=[('1 yaprak', 23), ('1 su bardağı (doğranmış)', 89 * SU_BARDAGI)]),
    Besin('Kırmızı lahana', SEBZE, u('11112'), keto=True, olcu=[('1 su bardağı (doğranmış)', 89 * SU_BARDAGI)]),
    Besin('Mantar', SEBZE, u('11260'), keto=True,
          olcu=[('1 adet (orta)', 18), ('1 su bardağı (dilimlenmiş)', 70 * SU_BARDAGI)]),
    Besin('Kereviz', SEBZE, u('11141'), alerjen=['Kereviz'], olcu=[('1 su bardağı', 156 * SU_BARDAGI)]),
    Besin('Pancar', SEBZE, u('11080'), olcu=[('1 adet (küçük)', 82)]),
    Besin('Enginar', SEBZE, u('11007'), fiyat=None),
    Besin('Bamya', SEBZE, u('11278'), atik=0, atik_not='dondurulmuş, ayıklanmış', keto=True,
          olcu=[('1 su bardağı', 100 * SU_BARDAGI)]),
    Besin('Semizotu', SEBZE, u('11427'), fiyat=None, keto=True, olcu=[('1 su bardağı', 43 * SU_BARDAGI)]),
    Besin('Turp', SEBZE, u('11429'), keto=True, olcu=[('1 adet', 4.5)]),
    Besin('Domates salçası', SEBZE, u('11546'), olcu=[('1 yemek kaşığı', 16), ('1 tatlı kaşığı', 16 * 2 / 3)]),

    # --- Meyve ---
    Besin('Elma', MEYVE, u('09003'), olcu=[('1 adet (küçük)', 149), ('1 adet (orta)', 182), ('1 adet (büyük)', 223)]),
    Besin('Armut', MEYVE, u('09252'), olcu=[('1 adet (küçük)', 148), ('1 adet (orta)', 178), ('1 adet (büyük)', 230)]),
    Besin('Muz', MEYVE, u('09040'), olcu=[('1 adet (küçük)', 101), ('1 adet (orta)', 118), ('1 adet (büyük)', 136)]),
    Besin('Portakal', MEYVE, u('09200'), olcu=[('1 adet (küçük)', 96), ('1 adet (orta)', 131), ('1 adet (büyük)', 184)]),
    Besin('Mandalina', MEYVE, u('09218'), olcu=[('1 adet (küçük)', 76), ('1 adet (orta)', 88), ('1 adet (büyük)', 120)]),
    Besin('Greyfurt', MEYVE, u('09112'), olcu=[('1/2 adet', 123)]),
    Besin('Limon', MEYVE, u('09150'), olcu=[('1 adet', 58)]),
    Besin('Kivi', MEYVE, u('09148'), olcu=[('1 adet', 69)]),
    Besin('Çilek', MEYVE, u('09316'), fiyat=None, olcu=[('1 adet (büyük)', 18), ('1 su bardağı', 144 * SU_BARDAGI)]),
    Besin('Üzüm', MEYVE, u('09132'), olcu=[('10 adet', 49), ('1 su bardağı', 151 * SU_BARDAGI)]),
    Besin('Karpuz', MEYVE, u('09326'), olcu=[('1 dilim', 286)]),
    Besin('Kavun', MEYVE, u('09183'), olcu=[('1 dilim', 164)]),
    Besin('Şeftali', MEYVE, u('09236'), olcu=[('1 adet (küçük)', 130), ('1 adet (orta)', 150), ('1 adet (büyük)', 175)]),
    Besin('Kayısı', MEYVE, u('09021'), olcu=[('1 adet', 35)]),
    Besin('Erik', MEYVE, u('09279'), olcu=[('1 su bardağı (dilimlenmiş)', 165 * SU_BARDAGI)]),
    Besin('Kiraz', MEYVE, u('09070'), olcu=[('1 adet', 8.2), ('1 su bardağı', 154 * SU_BARDAGI)]),
    Besin('Vişne', MEYVE, u('09063'), fiyat=None, olcu=[('1 su bardağı', 155 * SU_BARDAGI)]),
    Besin('Nar', MEYVE, u('09286'), olcu=[('1 adet', 282), ('1 su bardağı (taneleri)', 174 * SU_BARDAGI)]),
    Besin('Ayva', MEYVE, u('09296')),
    Besin('İncir', MEYVE, u('09089'), fiyat=None,
          olcu=[('1 adet (küçük)', 40), ('1 adet (orta)', 50), ('1 adet (büyük)', 64)]),
    Besin('Kuru kayısı', MEYVE, u('09032'), alerjen=['Sülfit'], olcu=[('1 adet', 7)],
          not_='USDA kaydı kükürtlü (sülfitli) kuru kayısıdır; 1 adet = 2 yarım (3,5 g).'),
    Besin('Kuru üzüm', MEYVE, u('09298'), olcu=[('1 yemek kaşığı', 145 / 16)]),
    Besin('Kuru incir', MEYVE, u('09094')),
    Besin('Hurma', MEYVE, u('09087'), olcu=[('1 adet', 7.1)]),

    # --- Yağ, zeytin ve yağlı tohum ---
    Besin('Zeytinyağı', YAG, u('04053'), yogunluk=216 / 236.6, keto=True,
          olcu=[('1 yemek kaşığı', 13.5), ('1 tatlı kaşığı', 9), ('1 çay kaşığı', 4.5)]),
    Besin('Ayçiçek yağı', YAG, u('04506'), yogunluk=218 / 236.6, keto=True,
          olcu=[('1 yemek kaşığı', 13.6), ('1 tatlı kaşığı', 9), ('1 çay kaşığı', 4.5)]),
    Besin('Tereyağı', YAG, u('01145'), alerjen=['Süt'], keto=True, **SUT_URUNU,
          olcu=[('1 yemek kaşığı', 14.2), ('1 tatlı kaşığı', 14.2 * 2 / 3), ('1 çay kaşığı', 14.2 / 3)]),
    Besin('Siyah zeytin', YAG, t(388), keto=True, olcu=[('1 adet', 'usda:09193:large')]),
    Besin('Yeşil zeytin', YAG, t(391), keto=True, olcu=[('1 adet', 'usda:09195:olive')]),
    Besin('Avokado', YAG, u('09038'), adet_gram=136, keto=True, olcu=[('1 adet', 136)]),
    Besin('Ceviz', YAG, u('12155'), atik=0, atik_not='ceviz içi', alerjen=['Sert kabuklu meyveler'], keto=True,
          olcu=[('1 adet (2 yarım)', 28.35 / 14 * 2)]),
    Besin('Badem', YAG, u('12061'), atik=0, atik_not='badem içi', alerjen=['Sert kabuklu meyveler'], keto=True,
          olcu=[('10 adet', 12)]),
    Besin('Fındık', YAG, u('12120'), atik=0, atik_not='fındık içi', alerjen=['Sert kabuklu meyveler'], keto=True,
          olcu=[('10 adet', 14)]),
    Besin('Antep fıstığı', YAG, u('12151'), atik_not='USDA: kabuk (kabuklu satılıyor)',
          alerjen=['Sert kabuklu meyveler'], olcu=[('10 adet', 7)]),
    Besin('Kaju', YAG, u('12087'), alerjen=['Sert kabuklu meyveler']),
    Besin('Yer fıstığı', YAG, u('16087'), alerjen=['Yer fıstığı'],
          olcu=[('1 su bardağı', 146 * SU_BARDAGI), ('1 yemek kaşığı', 146 / 16)]),
    Besin('Fıstık ezmesi', YAG, u('16398'), alerjen=['Yer fıstığı'],
          olcu=[('1 yemek kaşığı', 16), ('1 tatlı kaşığı', 16 * 2 / 3)]),
    Besin('Tahin', YAG, u('12166'), alerjen=['Susam'], olcu=[('1 yemek kaşığı', 15), ('1 tatlı kaşığı', 10)]),
    Besin('Chia tohumu', YAG, u('12006'), keto=True),
    Besin('Keten tohumu', YAG, u('12220'), keto=True,
          olcu=[('1 yemek kaşığı', 10.3), ('1 tatlı kaşığı', 6.8), ('1 çay kaşığı', 3.4)]),
    Besin('Kabak çekirdeği', YAG, u('12014'), atik=0, atik_not='kabuksuz (iç)', keto=True,
          olcu=[('1 yemek kaşığı', 129 / 16)]),
    Besin('Ay çekirdeği', YAG, u('12036'), atik_not='USDA: kabuk (kabuklu satılıyor)',
          olcu=[('1 yemek kaşığı', 140 / 16)]),
    Besin('Susam', YAG, u('12023'), alerjen=['Susam'], olcu=[('1 yemek kaşığı', 9), ('1 tatlı kaşığı', 6)]),

    # --- İçecek ---
    Besin('Maden suyu', ICECEK, u('14121'), yogunluk=1.0, keto=True, olcu=[('1 şişe (200 ml)', 200)]),
    Besin('Yeşil çay', ICECEK, u('14278'), fiyat=None, keto=True, olcu=[('1 su bardağı', 245 * SU_BARDAGI)]),
    Besin('Siyah çay', ICECEK, u('14355'), fiyat=None, keto=True, olcu=[('1 su bardağı', 237 * SU_BARDAGI)]),
    Besin('Filtre kahve', ICECEK, u('14209'), fiyat=None, keto=True, olcu=[('1 su bardağı', 237 * SU_BARDAGI)]),
    Besin('Bitki çayı', ICECEK, u('14381'), fiyat=None, keto=True, olcu=[('1 su bardağı', 237 * SU_BARDAGI)]),
    Besin('Portakal suyu', ICECEK, u('09206'), yogunluk=248 / 236.6, olcu=[('1 su bardağı', 248 * SU_BARDAGI)]),

    # --- Şeker ve tatlılar ---
    Besin('Bal', SEKER, u('19296'), vegan=False,
          olcu=[('1 yemek kaşığı', 21), ('1 tatlı kaşığı', 339 / 48 * 2), ('1 çay kaşığı', 339 / 48)]),
    Besin('Pekmez', SEKER, t(527), olcu=[('1 yemek kaşığı', 'usda:19304:tbsp'), ('1 tatlı kaşığı', 20 * 2 / 3)]),
    Besin('Reçel', SEKER, u('19297'), olcu=[('1 yemek kaşığı', 20), ('1 tatlı kaşığı', 20 * 2 / 3)]),
    Besin('Bitter çikolata', SEKER, u('19904'), vegan=False, alerjen=['Süt', 'Soya', 'Sert kabuklu meyveler'],
          not_='Değerler %70-85 kakaolu çikolata içindir. Çoğu üründe soya lesitini ve "süt, fındık içerebilir" '
               'uyarısı olduğundan bu alerjenler de işaretlendi.'),
    Besin('Toz şeker', SEKER, u('19335'),
          olcu=[('1 yemek kaşığı', 4.2 * 3), ('1 tatlı kaşığı', 4.2 * 2), ('1 çay kaşığı', 4.2)]),
]

# Beyaz ekmeğin marketlerde gramajı yazılı ürünü yok; Düzce'deki fırın tarifesi kullanıldı.
TARIFE = {
    'tarife:ekmek': {
        'fiyat': Decimal('17.50'), 'gram': Decimal('200'), 'tarih': '2026-04-01',
        'kaynak': 'Türkiye Fırıncılar Federasyonu tarifesi, Düzce dahil 11 il: 200 g ekmek 17,50 TL '
                  '(Bloomberg HT, 1 Nisan 2026)',
    }
}


def satirlar(dizin: Path, ad: str):
    with open(dizin / ad, encoding='latin-1') as f:
        for satir in f:
            satir = satir.rstrip('\r\n')
            if satir:
                yield [a.strip('~') for a in satir.split('^')]


def usda_onbellegi_kur(dizin: Path) -> dict:
    gerekli = {b.kaynak[1] for b in BESINLER if b.kaynak[0] == 'USDA'} | set(EK_USDA)
    kayit = {}
    for r in satirlar(dizin, 'FOOD_DES.txt'):
        if r[0] in gerekli:
            kayit[r[0]] = {'ad': r[2], 'atik': float(r[8] or 0), 'atik_aciklama': r[7], 'besin': {}, 'olcu': []}
    eksik = gerekli - kayit.keys()
    if eksik:
        sys.exit(f'SR28 içinde bulunamayan kayıtlar: {sorted(eksik)}')
    for r in satirlar(dizin, 'NUT_DATA.txt'):
        if r[0] in kayit and r[1] in ('203', '204', '205', '208', '291'):
            kayit[r[0]]['besin'][r[1]] = float(r[2])
    for r in satirlar(dizin, 'WEIGHT.txt'):
        if r[0] in kayit:
            kayit[r[0]]['olcu'].append([float(r[2]), r[3], float(r[4])])
    veri = {
        'kaynak': 'USDA, Agricultural Research Service. USDA National Nutrient Database for Standard Reference, '
                  'Release 28 (FoodData Central SR Legacy). Kamu malıdır.',
        'besin_kodlari': {'208': 'Enerji (kcal)', '203': 'Protein (g)', '204': 'Yağ (g)',
                          '205': 'Karbonhidrat, farktan (g, lif dahil)', '291': 'Diyet lifi (g)'},
        'kayitlar': dict(sorted(kayit.items())),
    }
    USDA_ONBELLEK.write_text(json.dumps(veri, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    return veri


def ondalik(sayi, basamak: str) -> Decimal:
    return Decimal(str(sayi)).quantize(Decimal(basamak), rounding=ROUND_HALF_UP)


def olcu_gram(deger, usda: dict) -> float:
    if not isinstance(deger, str):
        return float(deger)
    _, ndb, tarif = deger.split(':', 2)
    olculer = usda[ndb]['olcu']
    if tarif == 'cup/16':
        miktar, _, gram = next(o for o in olculer if o[1].startswith('cup'))
        return gram / miktar / 16
    if tarif == 'tbsp':
        miktar, _, gram = next(o for o in olculer if 'tbsp' in o[1])
        return gram / miktar
    miktar, _, gram = next(o for o in olculer if tarif in o[1])
    return gram / miktar


def uret(usda_veri: dict) -> list[dict]:
    usda = usda_veri['kayitlar']
    turkomp = json.loads(TURKOMP.read_text(encoding='utf-8'))
    fiyat_veri = json.loads(FIYATLAR.read_text(encoding='utf-8'))
    fiyatlar = fiyat_veri['besinler']
    adlar = set()
    kullanilan_fiyat = set()
    satir_listesi = []
    for b in BESINLER:
        if b.ad in adlar:
            sys.exit(f'Aynı ad iki kez: {b.ad}')
        adlar.add(b.ad)
        if len(b.ad) > 100:
            sys.exit(f'Ad 100 karakteri geçiyor: {b.ad}')

        if b.kaynak[0] == 'USDA':
            k = usda[b.kaynak[1]]
            n = k['besin']
            kcal, protein, yag = n['208'], n['203'], n['204']
            karb = max(n.get('205', 0.0) - n.get('291', 0.0), 0.0)
            kaynak = f'USDA SR28 #{b.kaynak[1]}'
            kaynak_ad = k['ad']
            usda_atik = k['atik'] / 100
        else:
            ad, kcal, protein, yag, karb, _lif = turkomp['besinler'][b.kaynak[1]]
            kaynak = f'TürKomp #{b.kaynak[1]}'
            kaynak_ad = ad
            usda_atik = 0.0
        atik = usda_atik if b.atik is None else b.atik

        paket_fiyat = paket_gram = fiyat_tarihi = uygulanan_atik = None
        fiyat_aciklama = ''
        if b.fiyat is not None:
            anahtar = b.ad if b.fiyat == '=' else b.fiyat
            if anahtar in TARIFE:
                tf = TARIFE[anahtar]
                paket_fiyat, paket_gram, fiyat_tarihi = tf['fiyat'], tf['gram'], tf['tarih']
                fiyat_aciklama = tf['kaynak']
                uygulanan_atik = 0.0
            else:
                if anahtar not in fiyatlar:
                    sys.exit(f'Fiyat yok: {anahtar}')
                kullanilan_fiyat.add(anahtar)
                birim, teklif, urun, ortanca, *_ = fiyatlar[anahtar]
                uygulanan_atik = atik
                if birim == 'kg':
                    gram = 1000 * (1 - atik)
                    fiyat = ortanca
                elif birim == 'lt':
                    if b.yogunluk is None:
                        sys.exit(f'Litreyle satılıyor ama yoğunluk yok: {b.ad}')
                    gram = 1000 * b.yogunluk * (1 - atik)
                    fiyat = ortanca
                else:
                    if b.adet_gram is None:
                        sys.exit(f'Adetle satılıyor ama adet gramı yok: {b.ad}')
                    # Adet gramı zaten yenilebilir kısımdır; atık payı ayrıca düşülmez.
                    gram = b.adet_gram * b.paket_adet
                    fiyat = ortanca * b.paket_adet
                    uygulanan_atik = 0.0
                paket_fiyat = ondalik(fiyat, '0.01')
                paket_gram = ondalik(gram, '0.1')
                fiyat_tarihi = fiyat_veri['tarih']
                fiyat_aciklama = f'marketfiyati.org.tr ortanca, {teklif} teklif / {urun} ürün, ₺/{birim}'

        olculer = []
        for birim, deger in b.olcu:
            gram = ondalik(olcu_gram(deger, usda), '0.1')
            if len(birim) > 30 or gram <= 0:
                sys.exit(f'Geçersiz ölçü: {b.ad} {birim}')
            olculer.append((birim, gram))
        if len({o[0] for o in olculer}) != len(olculer):
            sys.exit(f'Aynı ölçü iki kez: {b.ad}')

        satir_listesi.append({
            'ad': b.ad, 'grup': b.grup, 'kaynak': kaynak, 'kaynak_ad': kaynak_ad,
            'kcal': ondalik(kcal, '0.1'), 'protein': ondalik(protein, '0.1'),
            'yag': ondalik(yag, '0.1'), 'karb': ondalik(karb, '0.1'),
            'keto': b.keto, 'vej': b.vej, 'vegan': b.vegan and b.vej,
            'paket_fiyat': paket_fiyat, 'paket_gram': paket_gram, 'fiyat_tarihi': fiyat_tarihi,
            'fiyat_aciklama': fiyat_aciklama, 'atik': uygulanan_atik, 'atik_not': b.atik_not,
            'olculer': olculer, 'alerjenler': b.alerjen, 'not': b.not_,
        })

    fazla = set(fiyatlar) - kullanilan_fiyat
    if fazla:
        print('Uyarı: kullanılmayan fiyatlar:', ', '.join(sorted(fazla)))
    return satir_listesi


def sql_metin(s: str) -> str:
    return "N'" + s.replace("'", "''") + "'"


def sql_sayi(d) -> str:
    return 'NULL' if d is None else str(d)


def sql_yaz(satir_listesi: list[dict]) -> None:
    alerjen_say = sum(len(s['alerjenler']) for s in satir_listesi)
    olcu_say = sum(len(s['olculer']) for s in satir_listesi)
    fiyatli = sum(1 for s in satir_listesi if s['paket_fiyat'] is not None)
    b = []
    b.append(f"""/*
    DiyetBütçem: besin veritabanı ({len(satir_listesi)} besin, {olcu_say} ev ölçüsü, {alerjen_say} alerjen bağı)

    Bu dosya veritabani/kaynak/besinler_uret.py ile üretilir; elle düzenlemeyin.
    Kaynaklar ve hesap yöntemi: veritabani/kaynak/README.md

    Besin değerleri (100 g yenilebilir kısım; karbonhidrat lif hariç):
      - TürKomp, Ulusal Gıda Kompozisyon Veri Tabanı, versiyon 1.0, https://turkomp.tarimorman.gov.tr/
      - USDA FoodData Central, SR Legacy (Release 28), https://fdc.nal.usda.gov/
    Fiyatlar: marketfiyati.org.tr, 4 Aralık 2026 ({fiyatli} besinde; kaynağı olmayan fiyat boş).
    PaketGram yenilebilir gramdır: 1 kg muzun paketi, kabuğu düşülerek 640 g yazılır.

    Ne yapar:
      - Besin tablosuna Kaynak kolonunu ekler (yoksa).
      - "{YENI_GRUP}" besin grubunu ekler (yoksa).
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

IF NOT EXISTS (SELECT 1 FROM dbo.BesinGrubu WHERE Ad = {sql_metin(YENI_GRUP)})
    INSERT INTO dbo.BesinGrubu (Ad) VALUES ({sql_metin(YENI_GRUP)});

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
VALUES""")
    degerler = []
    for s in satir_listesi:
        tarih = 'NULL' if s['fiyat_tarihi'] is None else f"'{s['fiyat_tarihi']}'"
        degerler.append(
            f"    ({sql_metin(s['ad'])}, {sql_metin(s['grup'])}, {s['kcal']}, {s['protein']}, {s['yag']}, {s['karb']}, "
            f"{sql_sayi(s['paket_fiyat'])}, {sql_sayi(s['paket_gram'])}, {tarih}, "
            f"{int(s['keto'])}, {int(s['vej'])}, {int(s['vegan'])}, {sql_metin(s['kaynak'])})")
    b.append(',\n'.join(degerler) + ';')
    b.append("""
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
VALUES""")
    olcu_satirlari = [f"    ({sql_metin(s['ad'])}, {sql_metin(birim)}, {gram})"
                      for s in satir_listesi for birim, gram in s['olculer']]
    b.append(',\n'.join(olcu_satirlari) + ';')
    b.append("""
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
VALUES""")
    alerjen_satirlari = [f"    ({sql_metin(s['ad'])}, {sql_metin(a)})" for s in satir_listesi for a in s['alerjenler']]
    b.append(',\n'.join(alerjen_satirlari) + ';')
    b.append(f"""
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

-- Kontrol: sonuç en az {len(satir_listesi)} besin, {fiyatli} fiyatlı besin, {olcu_say} ölçü ve {alerjen_say} alerjen bağı göstermeli.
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
    DELETE FROM dbo.BesinGrubu WHERE Ad = {sql_metin(YENI_GRUP)};
    ALTER TABLE dbo.Besin DROP COLUMN IF EXISTS Kaynak;
*/
""")
    SQL_DOSYASI.write_text('\n'.join(b), encoding='utf-8')


def csv_yaz(satir_listesi: list[dict]) -> None:
    with open(CSV_DOSYASI, 'w', encoding='utf-8-sig', newline='') as f:
        w = csv.writer(f, delimiter=';')
        w.writerow(['Ad', 'Grup', 'Kcal/100 g', 'Protein', 'Yağ', 'Karbonhidrat (lif hariç)', 'Keto', 'Vejetaryen',
                    'Vegan', 'Alerjenler', 'Paket fiyatı (TL)', 'Paket (yenilebilir g)', '100 g fiyatı (TL)',
                    'Fiyat tarihi', 'Fiyat kaynağı', 'Atık payı', 'Ev ölçüleri', 'Değer kaynağı',
                    'Kaynaktaki adı', 'Not'])
        for s in satir_listesi:
            yuz_gram = ''
            if s['paket_fiyat'] is not None:
                yuz_gram = str(ondalik(s['paket_fiyat'] / s['paket_gram'] * 100, '0.01')).replace('.', ',')
            atik = ''
            if s['atik'] is not None and (s['atik'] or s['atik_not']):
                atik = f"%{s['atik'] * 100:g}" + (f" ({s['atik_not']})" if s['atik_not'] else '')

            def sayi(d):
                return '' if d is None else str(d).replace('.', ',')
            w.writerow([
                s['ad'], s['grup'], sayi(s['kcal']), sayi(s['protein']), sayi(s['yag']), sayi(s['karb']),
                'evet' if s['keto'] else '', 'evet' if s['vej'] else '', 'evet' if s['vegan'] else '',
                ', '.join(s['alerjenler']), sayi(s['paket_fiyat']), sayi(s['paket_gram']), yuz_gram,
                s['fiyat_tarihi'] or '', s['fiyat_aciklama'], atik,
                ', '.join(f"{birim} = {str(gram).replace('.', ',')} g" for birim, gram in s['olculer']),
                s['kaynak'], s['kaynak_ad'], s['not'],
            ])


def main() -> None:
    if len(sys.argv) > 1:
        usda_veri = usda_onbellegi_kur(Path(sys.argv[1]))
    else:
        usda_veri = json.loads(USDA_ONBELLEK.read_text(encoding='utf-8'))
    satir_listesi = uret(usda_veri)
    sql_yaz(satir_listesi)
    csv_yaz(satir_listesi)
    fiyatli = sum(1 for s in satir_listesi if s['paket_fiyat'] is not None)
    print(f'{len(satir_listesi)} besin ({fiyatli} fiyatlı) -> {SQL_DOSYASI.name}, {CSV_DOSYASI.name}')


if __name__ == '__main__':
    main()
