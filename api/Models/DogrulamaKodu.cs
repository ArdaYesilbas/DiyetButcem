using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class DogrulamaKodu
{
    public int DogrulamaKoduId { get; set; }

    public int KullaniciId { get; set; }

    public string Amac { get; set; } = null!;

    public byte[] KodHash { get; set; } = null!;

    public byte DenemeSayisi { get; set; }

    public DateTime OlusturmaTarihi { get; set; }

    public DateTime BitisTarihi { get; set; }

    public DateTime? KullanimTarihi { get; set; }

    public virtual Kullanici Kullanici { get; set; } = null!;
}
