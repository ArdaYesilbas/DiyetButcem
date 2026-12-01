using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class BesinGrubu
{
    public int BesinGrubuId { get; set; }

    public string Ad { get; set; } = null!;

    public virtual ICollection<Besin> Besin { get; set; } = new List<Besin>();
}
