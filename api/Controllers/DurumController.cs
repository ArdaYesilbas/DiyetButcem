// [DURUM KODU] API'nin ayakta olduğunu gösteren basit uç: GET api/durum
using Microsoft.AspNetCore.Mvc;

namespace DiyetButcemApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class DurumController : ControllerBase
{
    [HttpGet]
    public IActionResult Get() => Ok(new { durum = "çalışıyor", zaman = DateTime.UtcNow });
}
