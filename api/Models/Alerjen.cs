using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class Alerjen
{
    public int AlerjenId { get; set; }

    public string Ad { get; set; } = null!;

    public virtual ICollection<Besin> Besin { get; set; } = new List<Besin>();

    public virtual ICollection<Kullanici> Kullanici { get; set; } = new List<Kullanici>();
}
