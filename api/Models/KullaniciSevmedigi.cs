using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class KullaniciSevmedigi
{
    public int KullaniciId { get; set; }

    public int BesinId { get; set; }

    public DateTime EklenmeTarihi { get; set; }

    public bool Kesin { get; set; }

    public virtual Besin Besin { get; set; } = null!;

    public virtual Kullanici Kullanici { get; set; } = null!;
}
