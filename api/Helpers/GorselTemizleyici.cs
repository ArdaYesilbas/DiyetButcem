// [GÖRSEL TEMİZLEYİCİ] Diyet listesi fotoğrafını Gemini'ye göndermeden önce içindeki kişisel bilgileri siler:
// konum (GPS), telefon modeli, çekim tarihi ve yorumlar. Görüntünün kendisine dokunulmaz.
using System.Buffers.Binary;

namespace DiyetButcemApi.Helpers;

public static class GorselTemizleyici
{
    /// <summary>
    /// JPEG, PNG ya da WEBP ise üst bilgisi silinmiş kopyasını ve türünü döner; başka bir biçimse ya da dosya
    /// bozuksa null. JPEG'de yalnızca yön bilgisi (telefon dik tutulduysa) korunur, yazı yan yatmasın diye.
    /// </summary>
    public static (byte[] Veri, string Tur)? Temizle(byte[] veri)
    {
        try
        {
            if (veri.Length > 3 && veri[0] == 0xFF && veri[1] == 0xD8 && veri[2] == 0xFF)
            {
                return Jpeg(veri) is { } jpeg ? (jpeg, "image/jpeg") : null;
            }

            if (veri.Length > 8 && veri.AsSpan(0, 8).SequenceEqual(PngImzasi))
            {
                return Png(veri) is { } png ? (png, "image/png") : null;
            }

            if (veri.Length > 12 && veri.AsSpan(0, 4).SequenceEqual("RIFF"u8) && veri.AsSpan(8, 4).SequenceEqual("WEBP"u8))
            {
                return Webp(veri) is { } webp ? (webp, "image/webp") : null;
            }
        }
        catch (ArgumentOutOfRangeException)
        {
            // Uzunluk alanları dosyanın dışını gösteriyor: bozuk dosya.
        }

        return null;
    }

    private static ReadOnlySpan<byte> PngImzasi => [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

    /// <summary>JPEG ya da PNG'nin genişliği ve yüksekliği (piksel); başka biçimde ya da okunamazsa null.</summary>
    public static (int Genislik, int Yukseklik)? Boyut(byte[] veri)
    {
        try
        {
            if (veri.Length > 24 && veri.AsSpan(0, 8).SequenceEqual(PngImzasi))
            {
                // İlk parça IHDR: genişlik 16., yükseklik 20. bayttan başlar.
                return ((int)BinaryPrimitives.ReadUInt32BigEndian(veri.AsSpan(16, 4)),
                    (int)BinaryPrimitives.ReadUInt32BigEndian(veri.AsSpan(20, 4)));
            }

            if (veri.Length < 4 || veri[0] != 0xFF || veri[1] != 0xD8)
            {
                return null;
            }

            var i = 2;
            while (i + 9 < veri.Length && veri[i] == 0xFF)
            {
                var isaret = veri[i + 1];
                if (isaret == 0xFF)
                {
                    i++;
                    continue;
                }

                // SOF bölümleri (C4, C8 ve CC değil): kesinlik, yükseklik, genişlik.
                if (isaret is >= 0xC0 and <= 0xCF and not 0xC4 and not 0xC8 and not 0xCC)
                {
                    return (BinaryPrimitives.ReadUInt16BigEndian(veri.AsSpan(i + 7, 2)),
                        BinaryPrimitives.ReadUInt16BigEndian(veri.AsSpan(i + 5, 2)));
                }

                if (isaret is 0xDA or 0xD9)
                {
                    return null;
                }

                i += 2 + BinaryPrimitives.ReadUInt16BigEndian(veri.AsSpan(i + 2, 2));
            }
        }
        catch (ArgumentOutOfRangeException)
        {
        }

        return null;
    }

    private static byte[]? Jpeg(byte[] veri)
    {
        var cikti = new MemoryStream(veri.Length);
        cikti.Write(veri, 0, 2); // SOI
        ushort? yon = null;
        var yonYazildi = false;
        var i = 2;
        while (i + 4 <= veri.Length)
        {
            if (veri[i] != 0xFF)
            {
                return null;
            }

            var isaret = veri[i + 1];
            if (isaret == 0xFF)
            {
                i++; // dolgu baytı
                continue;
            }

            if (isaret == 0xDA || isaret == 0xD9)
            {
                // Görüntü verisi başladı (ya da dosya bitti): kalanı olduğu gibi kopyalanır.
                YonYaz(cikti, yon, ref yonYazildi);
                cikti.Write(veri, i, veri.Length - i);
                return cikti.ToArray();
            }

            var uzunluk = BinaryPrimitives.ReadUInt16BigEndian(veri.AsSpan(i + 2, 2));
            if (uzunluk < 2 || i + 2 + uzunluk > veri.Length)
            {
                return null;
            }

            var bolum = veri.AsSpan(i, 2 + uzunluk);
            if (isaret == 0xE1)
            {
                // APP1: EXIF (konum, model, tarih) ya da XMP. Yalnızca yön bilgisi alınır.
                yon ??= ExifYonu(bolum[4..]);
            }
            else if (isaret is (>= 0xE3 and <= 0xED) or 0xEF or 0xFE)
            {
                // Üretici bilgileri, IPTC/Photoshop ve yorumlar: atlanır.
            }
            else
            {
                // APP0 (JFIF), APP2 (renk profili), APP14 (Adobe) ve görüntü tabloları kalır.
                if (isaret != 0xE0)
                {
                    YonYaz(cikti, yon, ref yonYazildi);
                }

                cikti.Write(bolum);
            }

            i += 2 + uzunluk;
        }

        return null;
    }

    /// <summary>EXIF'teki yön etiketi (0x0112); 1 (normal) ya da okunamıyorsa null.</summary>
    private static ushort? ExifYonu(ReadOnlySpan<byte> exif)
    {
        if (exif.Length < 14 || !exif[..6].SequenceEqual("Exif\0\0"u8))
        {
            return null;
        }

        var tiff = exif[6..];
        var buyukSonlu = tiff[0] == 'M';
        if (!buyukSonlu && tiff[0] != 'I')
        {
            return null;
        }

        var ifdYeri = Oku32(tiff, 4, buyukSonlu);
        if (ifdYeri < 8 || ifdYeri + 2 > (uint)tiff.Length)
        {
            return null;
        }

        var ifd = (int)ifdYeri;
        var sayi = Oku16(tiff, ifd, buyukSonlu);
        for (var n = 0; n < sayi; n++)
        {
            var kayit = ifd + 2 + n * 12;
            if (kayit + 12 > tiff.Length)
            {
                return null;
            }

            if (Oku16(tiff, kayit, buyukSonlu) == 0x0112)
            {
                var deger = Oku16(tiff, kayit + 8, buyukSonlu);
                return deger is >= 2 and <= 8 ? deger : null;
            }
        }

        return null;
    }

    private static ushort Oku16(ReadOnlySpan<byte> veri, int yer, bool buyukSonlu) => buyukSonlu
        ? BinaryPrimitives.ReadUInt16BigEndian(veri.Slice(yer, 2))
        : BinaryPrimitives.ReadUInt16LittleEndian(veri.Slice(yer, 2));

    private static uint Oku32(ReadOnlySpan<byte> veri, int yer, bool buyukSonlu) => buyukSonlu
        ? BinaryPrimitives.ReadUInt32BigEndian(veri.Slice(yer, 4))
        : BinaryPrimitives.ReadUInt32LittleEndian(veri.Slice(yer, 4));

    /// <summary>Yalnızca yön etiketini taşıyan en küçük EXIF bölümünü bir kez yazar.</summary>
    private static void YonYaz(MemoryStream cikti, ushort? yon, ref bool yazildi)
    {
        if (yazildi || yon is not ushort deger)
        {
            return;
        }

        yazildi = true;
        Span<byte> b =
        [
            0xFF, 0xE1, 0x00, 0x22,                         // APP1, uzunluk 34
            (byte)'E', (byte)'x', (byte)'i', (byte)'f', 0, 0,
            (byte)'M', (byte)'M', 0x00, 0x2A, 0, 0, 0, 8,    // TIFF başlığı, IFD0 8. baytta
            0x00, 0x01,                                     // 1 kayıt
            0x01, 0x12, 0x00, 0x03, 0, 0, 0, 1,             // Orientation, SHORT, 1 adet
            0x00, (byte)deger, 0, 0,                        // değer
            0, 0, 0, 0                                      // sonraki IFD yok
        ];
        cikti.Write(b);
    }

    private static byte[]? Png(byte[] veri)
    {
        var cikti = new MemoryStream(veri.Length);
        cikti.Write(veri, 0, 8);
        var i = 8;
        while (i + 12 <= veri.Length)
        {
            var uzunluk = BinaryPrimitives.ReadUInt32BigEndian(veri.AsSpan(i, 4));
            if (uzunluk > int.MaxValue || i + 12 + (long)uzunluk > veri.Length)
            {
                return null;
            }

            var tur = veri.AsSpan(i + 4, 4);
            var toplam = 12 + (int)uzunluk;
            // Metin, EXIF ve zaman parçaları atlanır.
            if (!tur.SequenceEqual("tEXt"u8) && !tur.SequenceEqual("zTXt"u8) && !tur.SequenceEqual("iTXt"u8)
                && !tur.SequenceEqual("eXIf"u8) && !tur.SequenceEqual("tIME"u8))
            {
                cikti.Write(veri, i, toplam);
            }

            i += toplam;
            if (tur.SequenceEqual("IEND"u8))
            {
                return cikti.ToArray();
            }
        }

        return null;
    }

    private static byte[]? Webp(byte[] veri)
    {
        var cikti = new MemoryStream(veri.Length);
        cikti.Write(veri, 0, 12);
        var i = 12;
        var vp8xYeri = -1;
        while (i + 8 <= veri.Length)
        {
            var tur = veri.AsSpan(i, 4);
            var uzunluk = BinaryPrimitives.ReadUInt32LittleEndian(veri.AsSpan(i + 4, 4));
            var toplam = 8 + (long)uzunluk + (uzunluk % 2);
            if (i + 8 + (long)uzunluk > veri.Length)
            {
                return null;
            }

            toplam = Math.Min(toplam, veri.Length - i);
            if (!tur.SequenceEqual("EXIF"u8) && !tur.SequenceEqual("XMP "u8))
            {
                if (tur.SequenceEqual("VP8X"u8))
                {
                    vp8xYeri = (int)cikti.Position;
                }

                cikti.Write(veri, i, (int)toplam);
            }

            i += (int)toplam;
        }

        var sonuc = cikti.ToArray();
        if (vp8xYeri >= 0 && vp8xYeri + 8 < sonuc.Length)
        {
            // VP8X bayraklarında "EXIF var" (0x08) ve "XMP var" (0x04) kaldırılır.
            sonuc[vp8xYeri + 8] &= unchecked((byte)~0x0C);
        }

        BinaryPrimitives.WriteUInt32LittleEndian(sonuc.AsSpan(4, 4), (uint)(sonuc.Length - 8));
        return sonuc;
    }
}
