using System;
using System.Collections.Generic;
using DiyetButcemApi.Models;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Data;

public partial class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options)
        : base(options)
    {
    }

    public virtual DbSet<Alerjen> Alerjen { get; set; }

    public virtual DbSet<Besin> Besin { get; set; }

    public virtual DbSet<BesinGrubu> BesinGrubu { get; set; }

    public virtual DbSet<BesinOlcu> BesinOlcu { get; set; }

    public virtual DbSet<DiyetListesi> DiyetListesi { get; set; }

    public virtual DbSet<DiyetPlani> DiyetPlani { get; set; }

    public virtual DbSet<DogrulamaKodu> DogrulamaKodu { get; set; }

    public virtual DbSet<Kullanici> Kullanici { get; set; }

    public virtual DbSet<KullaniciSevmedigi> KullaniciSevmedigi { get; set; }

    public virtual DbSet<KullaniciTercih> KullaniciTercih { get; set; }

    public virtual DbSet<ListeKalemi> ListeKalemi { get; set; }

    public virtual DbSet<ListeOkuma> ListeOkuma { get; set; }

    public virtual DbSet<PlanKalemi> PlanKalemi { get; set; }

    public virtual DbSet<RefreshToken> RefreshToken { get; set; }

    public virtual DbSet<Yetki> Yetki { get; set; }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<Alerjen>(entity =>
        {
            entity.HasIndex(e => e.Ad, "UQ_Alerjen_Ad").IsUnique();

            entity.Property(e => e.Ad).HasMaxLength(60);
        });

        modelBuilder.Entity<Besin>(entity =>
        {
            entity.HasIndex(e => e.BesinGrubuId, "IX_Besin_BesinGrubuId");

            entity.HasIndex(e => e.Ad, "UQ_Besin_Ad").IsUnique();

            entity.Property(e => e.Ad).HasMaxLength(100);
            entity.Property(e => e.Aktif).HasDefaultValue(true, "DF_Besin_Aktif");
            entity.Property(e => e.Karb100).HasColumnType("decimal(5, 1)");
            entity.Property(e => e.Kaynak).HasMaxLength(60);
            entity.Property(e => e.Kcal100).HasColumnType("decimal(6, 1)");
            entity.Property(e => e.PaketFiyat).HasColumnType("decimal(10, 2)");
            entity.Property(e => e.PaketGram).HasColumnType("decimal(8, 1)");
            entity.Property(e => e.Protein100).HasColumnType("decimal(5, 1)");
            entity.Property(e => e.Yag100).HasColumnType("decimal(5, 1)");

            entity.HasOne(d => d.BesinGrubu).WithMany(p => p.Besin)
                .HasForeignKey(d => d.BesinGrubuId)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_Besin_BesinGrubu");

            entity.HasMany(d => d.Alerjen).WithMany(p => p.Besin)
                .UsingEntity<Dictionary<string, object>>(
                    "BesinAlerjen",
                    r => r.HasOne<Alerjen>().WithMany()
                        .HasForeignKey("AlerjenId")
                        .OnDelete(DeleteBehavior.ClientSetNull)
                        .HasConstraintName("FK_BesinAlerjen_Alerjen"),
                    l => l.HasOne<Besin>().WithMany()
                        .HasForeignKey("BesinId")
                        .HasConstraintName("FK_BesinAlerjen_Besin"),
                    j =>
                    {
                        j.HasKey("BesinId", "AlerjenId");
                    });
        });

        modelBuilder.Entity<BesinGrubu>(entity =>
        {
            entity.HasIndex(e => e.Ad, "UQ_BesinGrubu_Ad").IsUnique();

            entity.Property(e => e.Ad).HasMaxLength(50);
        });

        modelBuilder.Entity<BesinOlcu>(entity =>
        {
            entity.HasIndex(e => new { e.BesinId, e.Birim }, "UQ_BesinOlcu_BesinId_Birim").IsUnique();

            entity.Property(e => e.Birim).HasMaxLength(30);
            entity.Property(e => e.Gram).HasColumnType("decimal(8, 1)");

            entity.HasOne(d => d.Besin).WithMany(p => p.BesinOlcu)
                .HasForeignKey(d => d.BesinId)
                .HasConstraintName("FK_BesinOlcu_Besin");
        });

        modelBuilder.Entity<DiyetListesi>(entity =>
        {
            entity.HasIndex(e => e.KullaniciId, "IX_DiyetListesi_KullaniciId");

            entity.Property(e => e.Baslik).HasMaxLength(100);
            entity.Property(e => e.DiyetTuru).HasMaxLength(30);
            entity.Property(e => e.Kaynak).HasMaxLength(10);
            entity.Property(e => e.OlusturmaTarihi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_DiyetListesi_OlusturmaTarihi");

            entity.HasOne(d => d.Kullanici).WithMany(p => p.DiyetListesi)
                .HasForeignKey(d => d.KullaniciId)
                .HasConstraintName("FK_DiyetListesi_Kullanici");
        });

        modelBuilder.Entity<DiyetPlani>(entity =>
        {
            entity.HasIndex(e => new { e.KullaniciId, e.IstekAnahtari }, "UQ_DiyetPlani_KullaniciId_IstekAnahtari").IsUnique();

            entity.Property(e => e.Butce).HasColumnType("decimal(10, 2)");
            entity.Property(e => e.OlusturmaTarihi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_DiyetPlani_OlusturmaTarihi");
            entity.Property(e => e.Surum)
                .IsRowVersion()
                .IsConcurrencyToken();
            entity.Property(e => e.TahminiMaliyet).HasColumnType("decimal(10, 2)");

            entity.HasOne(d => d.DiyetListesi).WithMany(p => p.DiyetPlani)
                .HasForeignKey(d => d.DiyetListesiId)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_DiyetPlani_DiyetListesi");

            entity.HasOne(d => d.Kullanici).WithMany(p => p.DiyetPlani)
                .HasForeignKey(d => d.KullaniciId)
                .HasConstraintName("FK_DiyetPlani_Kullanici");
        });

        modelBuilder.Entity<DogrulamaKodu>(entity =>
        {
            entity.HasIndex(e => new { e.KullaniciId, e.Amac }, "IX_DogrulamaKodu_KullaniciId_Amac");

            entity.Property(e => e.Amac).HasMaxLength(20);
            entity.Property(e => e.BitisTarihi).HasPrecision(0);
            entity.Property(e => e.KodHash).HasMaxLength(32);
            entity.Property(e => e.KullanimTarihi).HasPrecision(0);
            entity.Property(e => e.OlusturmaTarihi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_DogrulamaKodu_OlusturmaTarihi");

            entity.HasOne(d => d.Kullanici).WithMany(p => p.DogrulamaKodu)
                .HasForeignKey(d => d.KullaniciId)
                .HasConstraintName("FK_DogrulamaKodu_Kullanici");
        });

        modelBuilder.Entity<Kullanici>(entity =>
        {
            entity.HasIndex(e => e.Email, "UQ_Kullanici_Email").IsUnique();

            entity.HasIndex(e => e.GoogleId, "UX_Kullanici_GoogleId")
                .IsUnique()
                .HasFilter("([GoogleId] IS NOT NULL)");

            entity.Property(e => e.AdSoyad).HasMaxLength(100);
            entity.Property(e => e.Email).HasMaxLength(150);
            entity.Property(e => e.GoogleId).HasMaxLength(64);
            entity.Property(e => e.OlusturmaTarihi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_Kullanici_OlusturmaTarihi");
            entity.Property(e => e.SifreHash).HasMaxLength(32);
            entity.Property(e => e.SifreSalt).HasMaxLength(16);

            entity.HasOne(d => d.Yetki).WithMany(p => p.Kullanici)
                .HasForeignKey(d => d.YetkiId)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_Kullanici_Yetki");

            entity.HasMany(d => d.Alerjen).WithMany(p => p.Kullanici)
                .UsingEntity<Dictionary<string, object>>(
                    "KullaniciAlerjen",
                    r => r.HasOne<Alerjen>().WithMany()
                        .HasForeignKey("AlerjenId")
                        .OnDelete(DeleteBehavior.ClientSetNull)
                        .HasConstraintName("FK_KullaniciAlerjen_Alerjen"),
                    l => l.HasOne<Kullanici>().WithMany()
                        .HasForeignKey("KullaniciId")
                        .HasConstraintName("FK_KullaniciAlerjen_Kullanici"),
                    j =>
                    {
                        j.HasKey("KullaniciId", "AlerjenId");
                    });
        });

        modelBuilder.Entity<KullaniciSevmedigi>(entity =>
        {
            entity.HasKey(e => new { e.KullaniciId, e.BesinId });

            entity.Property(e => e.EklenmeTarihi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_KullaniciSevmedigi_EklenmeTarihi");

            entity.HasOne(d => d.Besin).WithMany(p => p.KullaniciSevmedigi)
                .HasForeignKey(d => d.BesinId)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_KullaniciSevmedigi_Besin");

            entity.HasOne(d => d.Kullanici).WithMany(p => p.KullaniciSevmedigi)
                .HasForeignKey(d => d.KullaniciId)
                .HasConstraintName("FK_KullaniciSevmedigi_Kullanici");
        });

        modelBuilder.Entity<KullaniciTercih>(entity =>
        {
            entity.HasKey(e => e.KullaniciId);

            entity.Property(e => e.KullaniciId).ValueGeneratedNever();
            entity.Property(e => e.Butce).HasColumnType("decimal(10, 2)");
            entity.Property(e => e.Donem)
                .HasMaxLength(10)
                .HasDefaultValue("Hafta", "DF_KullaniciTercih_Donem");
            entity.Property(e => e.GuncellemeTarihi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_KullaniciTercih_GuncellemeTarihi");

            entity.HasOne(d => d.Kullanici).WithOne(p => p.KullaniciTercih)
                .HasForeignKey<KullaniciTercih>(d => d.KullaniciId)
                .HasConstraintName("FK_KullaniciTercih_Kullanici");
        });

        modelBuilder.Entity<ListeKalemi>(entity =>
        {
            entity.HasIndex(e => e.DiyetListesiId, "IX_ListeKalemi_DiyetListesiId");

            entity.Property(e => e.Birim).HasMaxLength(30);
            entity.Property(e => e.Gram).HasColumnType("decimal(8, 1)");
            entity.Property(e => e.HamMetin).HasMaxLength(200);
            entity.Property(e => e.Miktar).HasColumnType("decimal(8, 2)");
            entity.Property(e => e.Ogun).HasMaxLength(10);

            entity.HasOne(d => d.Besin).WithMany(p => p.ListeKalemi)
                .HasForeignKey(d => d.BesinId)
                .HasConstraintName("FK_ListeKalemi_Besin");

            entity.HasOne(d => d.DiyetListesi).WithMany(p => p.ListeKalemi)
                .HasForeignKey(d => d.DiyetListesiId)
                .HasConstraintName("FK_ListeKalemi_DiyetListesi");
        });

        modelBuilder.Entity<ListeOkuma>(entity =>
        {
            entity.HasIndex(e => e.Tarih, "IX_ListeOkuma_Tarih");

            entity.Property(e => e.Tarih)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_ListeOkuma_Tarih");

            entity.HasOne(d => d.Kullanici).WithMany(p => p.ListeOkuma)
                .HasForeignKey(d => d.KullaniciId)
                .HasConstraintName("FK_ListeOkuma_Kullanici");
        });

        modelBuilder.Entity<PlanKalemi>(entity =>
        {
            entity.HasIndex(e => new { e.DiyetPlaniId, e.GunNo }, "IX_PlanKalemi_DiyetPlaniId_GunNo");

            entity.Property(e => e.DegisimNedeni).HasMaxLength(20);
            entity.Property(e => e.Gram).HasColumnType("decimal(8, 1)");
            entity.Property(e => e.Maliyet).HasColumnType("decimal(10, 2)");
            entity.Property(e => e.Ogun).HasMaxLength(10);

            entity.HasOne(d => d.Besin).WithMany(p => p.PlanKalemi)
                .HasForeignKey(d => d.BesinId)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_PlanKalemi_Besin");

            entity.HasOne(d => d.DiyetPlani).WithMany(p => p.PlanKalemi)
                .HasForeignKey(d => d.DiyetPlaniId)
                .HasConstraintName("FK_PlanKalemi_DiyetPlani");

            entity.HasOne(d => d.ListeKalemi).WithMany(p => p.PlanKalemi)
                .HasForeignKey(d => d.ListeKalemiId)
                .HasConstraintName("FK_PlanKalemi_ListeKalemi");
        });

        modelBuilder.Entity<RefreshToken>(entity =>
        {
            entity.HasIndex(e => e.KullaniciId, "IX_RefreshToken_KullaniciId");

            entity.HasIndex(e => e.TokenHash, "UQ_RefreshToken_TokenHash").IsUnique();

            entity.Property(e => e.BitisTarihi).HasPrecision(0);
            entity.Property(e => e.IptalTarihi).HasPrecision(0);
            entity.Property(e => e.OlusturmaTarihi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysutcdatetime())", "DF_RefreshToken_OlusturmaTarihi");
            entity.Property(e => e.TokenHash).HasMaxLength(32);

            entity.HasOne(d => d.Kullanici).WithMany(p => p.RefreshToken)
                .HasForeignKey(d => d.KullaniciId)
                .HasConstraintName("FK_RefreshToken_Kullanici");
        });

        modelBuilder.Entity<Yetki>(entity =>
        {
            entity.HasIndex(e => e.Ad, "UQ_Yetki_Ad").IsUnique();

            entity.Property(e => e.Ad).HasMaxLength(30);
        });

        OnModelCreatingPartial(modelBuilder);
    }

    partial void OnModelCreatingPartial(ModelBuilder modelBuilder);
}
