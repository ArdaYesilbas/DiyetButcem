using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class RefreshToken
{
    public int RefreshTokenId { get; set; }

    public int KullaniciId { get; set; }

    public byte[] TokenHash { get; set; } = null!;

    public DateTime OlusturmaTarihi { get; set; }

    public DateTime BitisTarihi { get; set; }

    public DateTime? IptalTarihi { get; set; }

    public virtual Kullanici Kullanici { get; set; } = null!;
}
