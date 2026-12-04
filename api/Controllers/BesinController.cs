// [BESİN KODU] Besin arama ve besin grupları: GET api/besinler, GET api/besinler/gruplar
using System.ComponentModel.DataAnnotations;
using DiyetButcemApi.Data;
using DiyetButcemApi.DTOs;
using DiyetButcemApi.Helpers;
using DiyetButcemApi.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Controllers;

[ApiController]
[Route("api/besinler")]
[Authorize]
[ProducesResponseType(StatusCodes.Status401Unauthorized)]
public class BesinController(AppDbContext db) : ControllerBase
{
    /// <summary>
    /// Etkin besinler. <paramref name="ara"/> verilirse adında geçenler döner; Türkçe harf ve büyük/küçük harf
    /// farkı gözetilmez ("cilek" Çilek'i bulur). Adı aranan sözcükle başlayanlar önce gelir.
    /// <paramref name="grupId"/> verilirse yalnızca o gruptakiler.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<List<BesinYaniti>>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<List<BesinYaniti>>> Listele(
        [FromQuery, StringLength(50, ErrorMessage = "Arama en fazla 50 karakter olabilir.")] string? ara,
        [FromQuery] int? grupId)
    {
        var sorgu = db.Besin.AsNoTracking().Where(b => b.Aktif);
        if (grupId is int grup)
        {
            sorgu = sorgu.Where(b => b.BesinGrubuId == grup);
        }

        // Besin sayısı küçük (yüz kadar): hepsi okunur, arama ve sıralama C#'ta yapılır.
        // Veritabanının harmanlaması Türkçe olmayabilir; "ı" ile "i"yi aynı saymak burada daha kolay.
        var besinler = await sorgu
            .Include(b => b.BesinGrubu)
            .Include(b => b.Alerjen)
            .Include(b => b.BesinOlcu)
            .AsSplitQuery()
            .ToListAsync();

        var aranan = Arama.Sadelestir(ara);
        IEnumerable<Besin> sonuc = aranan.Length == 0
            ? besinler.OrderBy(b => b.Ad, Siralama.Turkce)
            : besinler
                .Select(b => (Besin: b, Sira: Arama.Sira(Arama.Sadelestir(b.Ad), aranan)))
                .Where(x => x.Sira >= 0)
                .OrderBy(x => x.Sira)
                .ThenBy(x => x.Besin.Ad, Siralama.Turkce)
                .Select(x => x.Besin);

        return sonuc.Select(Yanit).ToList();
    }

    /// <summary>İçinde etkin besin olan gruplar, veritabanındaki sırasıyla.</summary>
    [HttpGet("gruplar")]
    [ProducesResponseType<List<BesinGrubuYaniti>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<BesinGrubuYaniti>>> Gruplar()
    {
        return await db.BesinGrubu
            .AsNoTracking()
            .Where(g => g.Besin.Any(b => b.Aktif))
            .OrderBy(g => g.BesinGrubuId)
            .Select(g => new BesinGrubuYaniti(g.BesinGrubuId, g.Ad, g.Besin.Count(b => b.Aktif)))
            .ToListAsync();
    }

    private static BesinYaniti Yanit(Besin b)
    {
        BesinFiyatYaniti? fiyat = null;
        if (b.PaketFiyat is decimal paketFiyat && b.PaketGram is decimal paketGram && paketGram > 0)
        {
            var yuzGram = Math.Round(paketFiyat / paketGram * 100, 2, MidpointRounding.AwayFromZero);
            fiyat = new BesinFiyatYaniti(paketFiyat, paketGram, yuzGram, b.FiyatTarihi);
        }

        return new BesinYaniti(
            b.BesinId,
            b.Ad,
            b.BesinGrubuId,
            b.BesinGrubu.Ad,
            b.Kcal100,
            b.Protein100,
            b.Yag100,
            b.Karb100,
            b.KetoUygun,
            b.Vejetaryen,
            b.Vegan,
            b.Alerjen
                .OrderBy(a => a.Ad, Siralama.Turkce)
                .Select(a => new AlerjenYaniti(a.AlerjenId, a.Ad))
                .ToList(),
            b.BesinOlcu
                .OrderBy(o => o.BesinOlcuId)
                .Select(o => new BesinOlcuYaniti(o.Birim, o.Gram))
                .ToList(),
            fiyat,
            b.Kaynak);
    }
}
