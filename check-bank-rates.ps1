[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$headers = @{
  "User-Agent" = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
  "Accept"     = "text/html,application/xhtml+xml"
}

$results = @()

# 1. Banesco (HTML directo)
try {
  $url = "https://www.banesco.com/informacion-de-interes/tasas-activas"
  $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 15 -Headers $headers
  $plain = [regex]::Replace($resp.Content, '<[^>]+>', ' ')
  $plain = [regex]::Replace($plain, '\s+', ' ')
  $m = [regex]::Match($plain, 'Tarjetas\s+de\s+Cr[eé]dito[\s\S]{0,140}?(\d{1,2}[.,]\d{1,2})\s*%', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
  if ($m.Success) {
    $val = [double]::Parse($m.Groups[1].Value.Replace(',', '.'), [System.Globalization.CultureInfo]::InvariantCulture)
    $results += [PSCustomObject]@{ bank = "Banesco"; status = "ok"; annualRate = [Math]::Round($val, 2); url = $url }
  } else {
    $results += [PSCustomObject]@{ bank = "Banesco"; status = "not_found"; annualRate = $null; url = $url }
  }
} catch {
  $results += [PSCustomObject]@{ bank = "Banesco"; status = "error"; annualRate = $null; error = $_.Exception.Message }
}

# 2. BNC (HTML directo)
try {
  $url = "https://www.bncenlinea.com/productos-y-servicios/Tasas-y-Tarifas-BNC"
  $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 15 -Headers $headers
  $plain = [System.Net.WebUtility]::HtmlDecode([regex]::Replace($resp.Content, '<[^>]+>', ' '))
  $plain = [regex]::Replace($plain, '\s+', ' ')
  $m = [regex]::Match($plain, 'Tasa\s+Activa\s+Tarjetas\s+de\s+Cr[eé]dito[\s\S]{0,120}?(\d{1,2}[.,]\d{1,2})\s*%', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
  if ($m.Success) {
    $val = [double]::Parse($m.Groups[1].Value.Replace(',', '.'), [System.Globalization.CultureInfo]::InvariantCulture)
    $results += [PSCustomObject]@{ bank = "BNC (Banco Nacional de Crédito)"; status = "ok"; annualRate = [Math]::Round($val, 2); url = $url }
  } else {
    $results += [PSCustomObject]@{ bank = "BNC (Banco Nacional de Crédito)"; status = "not_found"; annualRate = $null; url = $url }
  }
} catch {
  $results += [PSCustomObject]@{ bank = "BNC (Banco Nacional de Crédito)"; status = "error"; annualRate = $null; error = $_.Exception.Message }
}

$results | ConvertTo-Json -Depth 3
