param(
  [int]$Port = 8080,
  [switch]$NoOpen
)

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Root = (Resolve-Path $PSScriptRoot).Path
$Listener = New-Object System.Net.HttpListener

$Started = $false
for ($p = $Port; $p -lt ($Port + 10); $p++) {
  try {
    $Listener = New-Object System.Net.HttpListener
    $Prefix = "http://localhost:$p/"
    $Listener.Prefixes.Add($Prefix)
    $Listener.Start()
    $Port = $p
    $Started = $true
    break
  } catch {
    $Listener.Close()
  }
}

if (-not $Started) {
  Write-Error "No se pudo iniciar el servidor local en los puertos $Port..$($Port+9)."
  exit 1
}

$Url = "http://localhost:$Port/"
Write-Host "=================================================" -ForegroundColor Cyan
Write-Host "  MiControl TDC ejecutandose en: $Url" -ForegroundColor Green
Write-Host "  Carpeta: $Root" -ForegroundColor Gray
Write-Host "  Endpoint BCV directo: ${Url}api/bcv-rate" -ForegroundColor Gray
Write-Host "  Presiona Ctrl+C para detener el servidor." -ForegroundColor Yellow
Write-Host "=================================================" -ForegroundColor Cyan

if (-not $NoOpen) {
  Start-Process $Url
}

$MimeTypes = @{
  ".html"        = "text/html; charset=utf-8"
  ".css"         = "text/css; charset=utf-8"
  ".js"          = "application/javascript; charset=utf-8"
  ".json"        = "application/json; charset=utf-8"
  ".webmanifest" = "application/manifest+json; charset=utf-8"
  ".svg"         = "image/svg+xml"
  ".png"         = "image/png"
  ".jpg"         = "image/jpeg"
  ".jpeg"        = "image/jpeg"
  ".webp"        = "image/webp"
  ".ico"         = "image/x-icon"
}

function Send-JsonResponse {
  param(
    [System.Net.HttpListenerResponse]$Response,
    [int]$StatusCode,
    [hashtable]$Payload
  )
  $Json = $Payload | ConvertTo-Json -Compress -Depth 4
  $Bytes = [System.Text.Encoding]::UTF8.GetBytes($Json)
  $Response.StatusCode = $StatusCode
  $Response.ContentType = "application/json; charset=utf-8"
  $Response.Headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
  $Response.ContentLength64 = $Bytes.Length
  $Response.OutputStream.Write($Bytes, 0, $Bytes.Length)
  $Response.Close()
}

function Get-BcvOfficialUsdRate {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $headers = @{
    "User-Agent" = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    "Accept"     = "text/html,application/xhtml+xml"
  }
  $resp = Invoke-WebRequest -Uri "https://www.bcv.org.ve/" -UseBasicParsing -TimeoutSec 15 -Headers $headers
  $html = $resp.Content

  $match = [regex]::Match($html, 'id="dolar"[\s\S]{0,900}?<strong[^>]*>\s*([0-9.,]+)\s*</strong>', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
  if (-not $match.Success) {
    throw "No se encontró el bloque USD (#dolar) en la página del BCV."
  }

  $rawRate = $match.Groups[1].Value.Trim()
  $normalized = $rawRate.Replace('.', '').Replace(',', '.')
  $rateVal = [double]::Parse($normalized, [System.Globalization.CultureInfo]::InvariantCulture)
  if ($rateVal -le 0) {
    throw "La tasa extraída del BCV no es válida ($rawRate)."
  }
  $rateRounded = [Math]::Round($rateVal, 4)

  $dateMatch = [regex]::Match($html, 'date-display-single[^>]*>([^<]+)<', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
  $valueDate = if ($dateMatch.Success) {
    ([regex]::Replace($dateMatch.Groups[1].Value.Trim(), '\s+', ' '))
  } else {
    ""
  }

  return @{
    ok        = $true
    rate      = $rateRounded
    rawRate   = $rawRate
    valueDate = $valueDate
    source    = "Banco Central de Venezuela (bcv.org.ve)"
    sourceUrl = "https://www.bcv.org.ve/"
    updatedAt = (Get-Date).ToUniversalTime().ToString("o")
  }
}

function Get-BankActiveTdcRate {
  param([string]$BankName)

  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $headers = @{
    "User-Agent" = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    "Accept"     = "text/html,application/xhtml+xml"
  }

  $key = ($BankName | Out-String).Trim()

  if ($key -eq "Banesco") {
    $url = "https://www.banesco.com/informacion-de-interes/tasas-activas"
    $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 12 -Headers $headers
    $plain = [regex]::Replace($resp.Content, '<[^>]+>', ' ')
    $plain = [regex]::Replace($plain, '\s+', ' ')
    $m = [regex]::Match($plain, 'Tarjetas\s+de\s+Cr[eé]dito[\s\S]{0,140}?(\d{1,2}[.,]\d{1,2})\s*%', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($m.Success) {
      $val = [double]::Parse($m.Groups[1].Value.Replace(',', '.'), [System.Globalization.CultureInfo]::InvariantCulture)
      return @{
        ok         = $true
        live       = $true
        bank       = "Banesco"
        annualRate = [Math]::Round($val, 2)
        sourceUrl  = $url
        source     = "Banesco — Tasas Activas (en vivo)"
        updatedAt  = (Get-Date).ToUniversalTime().ToString("o")
      }
    }
    throw "No se encontró el porcentaje de Tarjetas de Crédito en banesco.com."
  }

  if ($key -like "BNC*") {
    $url = "https://www.bncenlinea.com/productos-y-servicios/Tasas-y-Tarifas-BNC"
    $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 12 -Headers $headers
    $plain = [System.Net.WebUtility]::HtmlDecode([regex]::Replace($resp.Content, '<[^>]+>', ' '))
    $plain = [regex]::Replace($plain, '\s+', ' ')
    $m = [regex]::Match($plain, 'Tasa\s+Activa\s+Tarjetas\s+de\s+Cr[eé]dito[\s\S]{0,120}?(\d{1,2}[.,]\d{1,2})\s*%', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($m.Success) {
      $val = [double]::Parse($m.Groups[1].Value.Replace(',', '.'), [System.Globalization.CultureInfo]::InvariantCulture)
      return @{
        ok         = $true
        live       = $true
        bank       = "BNC (Banco Nacional de Crédito)"
        annualRate = [Math]::Round($val, 2)
        sourceUrl  = $url
        source     = "BNC — Tasas y Tarifas (en vivo)"
        updatedAt  = (Get-Date).ToUniversalTime().ToString("o")
      }
    }
    throw "No se encontró el porcentaje de Tarjetas de Crédito en bncenlinea.com."
  }

  return @{
    ok       = $false
    live     = $false
    fallback = $true
    bank     = $key
    error    = "Este banco publica sus tasas activas en PDF o portal protegido; se usa la tasa oficial verificada del tarifario."
  }
}

try {
  while ($Listener.IsListening) {
    $Context = $Listener.GetContext()
    $Request = $Context.Request
    $Response = $Context.Response

    $AbsPath = $Request.Url.AbsolutePath

    # Direct BCV official rate proxy endpoint
    if ($AbsPath -eq "/api/bcv-rate") {
      try {
        $bcvData = Get-BcvOfficialUsdRate
        Send-JsonResponse -Response $Response -StatusCode 200 -Payload $bcvData
      } catch {
        Send-JsonResponse -Response $Response -StatusCode 502 -Payload @{
          ok    = $false
          error = "No se pudo obtener la tasa directa desde https://www.bcv.org.ve/: $($_.Exception.Message)"
        }
      }
      continue
    }

    # Direct Venezuelan bank active TDC interest rate endpoint
    if ($AbsPath -eq "/api/bank-rate") {
      $bankParam = ""
      if ($Request.QueryString["bank"]) {
        $bankParam = [System.Uri]::UnescapeDataString($Request.QueryString["bank"])
      }
      try {
        $bankData = Get-BankActiveTdcRate -BankName $bankParam
        Send-JsonResponse -Response $Response -StatusCode 200 -Payload $bankData
      } catch {
        Send-JsonResponse -Response $Response -StatusCode 200 -Payload @{
          ok       = $false
          live     = $false
          fallback = $true
          bank     = $bankParam
          error    = $_.Exception.Message
        }
      }
      continue
    }

    $RelPath = [System.Uri]::UnescapeDataString($AbsPath.TrimStart('/'))
    if ([string]::IsNullOrWhiteSpace($RelPath)) {
      $RelPath = "index.html"
    }

    $RelPath = $RelPath.Replace('/', [System.IO.Path]::DirectorySeparatorChar)
    $FullPath = [System.IO.Path]::GetFullPath((Join-Path $Root $RelPath))

    if (-not $FullPath.StartsWith($Root, [System.StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path $FullPath -PathType Leaf)) {
      $Response.StatusCode = 404
      $Buf = [System.Text.Encoding]::UTF8.GetBytes("404 - Archivo no encontrado")
      $Response.ContentType = "text/plain; charset=utf-8"
      $Response.ContentLength64 = $Buf.Length
      $Response.OutputStream.Write($Buf, 0, $Buf.Length)
      $Response.Close()
      continue
    }

    $Ext = [System.IO.Path]::GetExtension($FullPath).ToLowerInvariant()
    $ContentType = if ($MimeTypes.ContainsKey($Ext)) { $MimeTypes[$Ext] } else { "application/octet-stream" }

    $Bytes = [System.IO.File]::ReadAllBytes($FullPath)
    $Response.StatusCode = 200
    $Response.ContentType = $ContentType
    $Response.Headers["Cache-Control"] = "no-cache"
    $Response.ContentLength64 = $Bytes.Length
    $Response.OutputStream.Write($Bytes, 0, $Bytes.Length)
    $Response.Close()
  }
} finally {
  if ($Listener.IsListening) { $Listener.Stop() }
  $Listener.Close()
}
