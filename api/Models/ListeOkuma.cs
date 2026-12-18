using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class ListeOkuma
{
    public int ListeOkumaId { get; set; }

    public int KullaniciId { get; set; }

    public DateTime Tarih { get; set; }

    public bool Basarili { get; set; }

    public virtual Kullanici Kullanici { get; set; } = null!;
}
