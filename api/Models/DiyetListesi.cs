using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class DiyetListesi
{
    public int DiyetListesiId { get; set; }

    public int KullaniciId { get; set; }

    public string Baslik { get; set; } = null!;

    public string Kaynak { get; set; } = null!;

    public string? DiyetTuru { get; set; }

    public DateTime OlusturmaTarihi { get; set; }

    public bool Silindi { get; set; }

    public virtual ICollection<DiyetPlani> DiyetPlani { get; set; } = new List<DiyetPlani>();

    public virtual Kullanici Kullanici { get; set; } = null!;

    public virtual ICollection<ListeKalemi> ListeKalemi { get; set; } = new List<ListeKalemi>();
}
