using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class BesinOlcu
{
    public int BesinOlcuId { get; set; }

    public int BesinId { get; set; }

    public string Birim { get; set; } = null!;

    public decimal Gram { get; set; }

    public virtual Besin Besin { get; set; } = null!;
}
