using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class Yetki
{
    public int YetkiId { get; set; }

    public string Ad { get; set; } = null!;

    public virtual ICollection<Kullanici> Kullanici { get; set; } = new List<Kullanici>();
}
