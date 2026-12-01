using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class DiyetPlani
{
    public int DiyetPlaniId { get; set; }

    public int KullaniciId { get; set; }

    public int DiyetListesiId { get; set; }

    public DateOnly BaslangicTarihi { get; set; }

    public short GunSayisi { get; set; }

    public decimal Butce { get; set; }

    public decimal TahminiMaliyet { get; set; }

    public Guid IstekAnahtari { get; set; }

    public DateTime OlusturmaTarihi { get; set; }

    public byte[] Surum { get; set; } = null!;

    public bool Silindi { get; set; }

    public virtual DiyetListesi DiyetListesi { get; set; } = null!;

    public virtual Kullanici Kullanici { get; set; } = null!;

    public virtual ICollection<PlanKalemi> PlanKalemi { get; set; } = new List<PlanKalemi>();
}
