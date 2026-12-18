using System;
using System.Collections.Generic;

namespace DiyetButcemApi.Models;

public partial class Kullanici
{
    public int KullaniciId { get; set; }

    public string AdSoyad { get; set; } = null!;

    public string Email { get; set; } = null!;

    public byte[]? SifreSalt { get; set; }

    public byte[]? SifreHash { get; set; }

    public int YetkiId { get; set; }

    public DateTime OlusturmaTarihi { get; set; }

    public bool EpostaDogrulandi { get; set; }

    public string? GoogleId { get; set; }

    public virtual ICollection<DiyetListesi> DiyetListesi { get; set; } = new List<DiyetListesi>();

    public virtual ICollection<DiyetPlani> DiyetPlani { get; set; } = new List<DiyetPlani>();

    public virtual ICollection<DogrulamaKodu> DogrulamaKodu { get; set; } = new List<DogrulamaKodu>();

    public virtual ICollection<KullaniciSevmedigi> KullaniciSevmedigi { get; set; } = new List<KullaniciSevmedigi>();

    public virtual ICollection<ListeOkuma> ListeOkuma { get; set; } = new List<ListeOkuma>();

    public virtual KullaniciTercih? KullaniciTercih { get; set; }

    public virtual ICollection<RefreshToken> RefreshToken { get; set; } = new List<RefreshToken>();

    public virtual Yetki Yetki { get; set; } = null!;

    public virtual ICollection<Alerjen> Alerjen { get; set; } = new List<Alerjen>();
}
