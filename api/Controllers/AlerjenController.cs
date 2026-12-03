// [ALERJEN KODU] Profil ekranındaki alerji seçimi için 14 alerjenin listesi: GET api/alerjenler
using DiyetButcemApi.Data;
using DiyetButcemApi.DTOs;
using DiyetButcemApi.Helpers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DiyetButcemApi.Controllers;

[ApiController]
[Route("api/alerjenler")]
[Authorize]
public class AlerjenController(AppDbContext db) : ControllerBase
{
    [HttpGet]
    [ProducesResponseType<List<AlerjenYaniti>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<AlerjenYaniti>>> Listele()
    {
        var alerjenler = await db.Alerjen
            .AsNoTracking()
            .Select(a => new AlerjenYaniti(a.AlerjenId, a.Ad))
            .ToListAsync();

        // Sıralama C#'ta yapılır: veritabanının harmanlaması Türkçe olmayabilir (Ç, Ş, Ü yanlış yere düşmesin).
        return alerjenler.OrderBy(a => a.Ad, Siralama.Turkce).ToList();
    }
}
