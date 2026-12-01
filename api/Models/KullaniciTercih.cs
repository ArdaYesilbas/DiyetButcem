using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class KullaniciTercih
{
    public int KullaniciId { get; set; }

    public decimal? Butce { get; set; }

    public string Donem { get; set; } = null!;

    public bool AlerjiOnayi { get; set; }

    public DateTime GuncellemeTarihi { get; set; }

    public virtual Kullanici Kullanici { get; set; } = null!;
}
