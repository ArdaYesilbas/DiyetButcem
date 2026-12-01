using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class PlanKalemi
{
    public int PlanKalemiId { get; set; }

    public int DiyetPlaniId { get; set; }

    public short GunNo { get; set; }

    public string Ogun { get; set; } = null!;

    public int BesinId { get; set; }

    public decimal Gram { get; set; }

    public decimal Maliyet { get; set; }

    public int? ListeKalemiId { get; set; }

    public string? DegisimNedeni { get; set; }

    public short Sira { get; set; }

    public virtual Besin Besin { get; set; } = null!;

    public virtual DiyetPlani DiyetPlani { get; set; } = null!;

    public virtual ListeKalemi? ListeKalemi { get; set; }
}
