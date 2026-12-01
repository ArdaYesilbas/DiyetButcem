using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class ListeKalemi
{
    public int ListeKalemiId { get; set; }

    public int DiyetListesiId { get; set; }

    public string Ogun { get; set; } = null!;

    public string HamMetin { get; set; } = null!;

    public int? BesinId { get; set; }

    public decimal? Miktar { get; set; }

    public string? Birim { get; set; }

    public decimal? Gram { get; set; }

    public byte SecenekNo { get; set; }

    public short Sira { get; set; }

    public virtual Besin? Besin { get; set; }

    public virtual DiyetListesi DiyetListesi { get; set; } = null!;

    public virtual ICollection<PlanKalemi> PlanKalemi { get; set; } = new List<PlanKalemi>();
}
