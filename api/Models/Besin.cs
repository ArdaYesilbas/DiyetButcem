using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class Besin
{
    public int BesinId { get; set; }

    public string Ad { get; set; } = null!;

    public int BesinGrubuId { get; set; }

    public decimal Kcal100 { get; set; }

    public decimal Protein100 { get; set; }

    public decimal Yag100 { get; set; }

    public decimal Karb100 { get; set; }

    public decimal? PaketFiyat { get; set; }

    public decimal? PaketGram { get; set; }

    public DateOnly? FiyatTarihi { get; set; }

    public bool KetoUygun { get; set; }

    public bool Vejetaryen { get; set; }

    public bool Vegan { get; set; }

    public bool Aktif { get; set; }

    public string? Kaynak { get; set; }

    public virtual BesinGrubu BesinGrubu { get; set; } = null!;

    public virtual ICollection<BesinOlcu> BesinOlcu { get; set; } = new List<BesinOlcu>();

    public virtual ICollection<KullaniciSevmedigi> KullaniciSevmedigi { get; set; } = new List<KullaniciSevmedigi>();

    public virtual ICollection<ListeKalemi> ListeKalemi { get; set; } = new List<ListeKalemi>();

    public virtual ICollection<PlanKalemi> PlanKalemi { get; set; } = new List<PlanKalemi>();

    public virtual ICollection<Alerjen> Alerjen { get; set; } = new List<Alerjen>();
}
