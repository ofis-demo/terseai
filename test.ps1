# İkinci bilgisayar testi: temiz bir Windows makinesinde (GitHub Actions windows-latest) kurulum dosyasını
# indirir, sessizce kurar ve paketlenmiş programın duman testini çalıştırır.
# Kurulum dosyası herkese açık geçici adresten indirilir; test bitince adres kaldırılır.
$ErrorActionPreference = 'Stop'
$url = 'https://github.com/ofis-demo/sbp-office-ornek/releases/download/v1.0.0/SmartBlankPDF-Kurulum-1.0.0.exe'
$indir = Join-Path $env:RUNNER_TEMP 'sbp-indir'
$kurulum = Join-Path $indir 'SmartBlankPDF-Kurulum-1.0.0.exe'
$hedef = Join-Path $env:RUNNER_TEMP 'sbp-kur'
New-Item -ItemType Directory -Force -Path $indir | Out-Null
Write-Output ("WINDOWS=" + [System.Environment]::OSVersion.VersionString)
Write-Output ("MAKINE=" + $env:RUNNER_NAME)
curl.exe -L --fail --retry 3 --retry-delay 3 -sS -o $kurulum $url
if ($LASTEXITCODE -ne 0) { throw 'Kurulum indirilemedi.' }
$boyut = (Get-Item -LiteralPath $kurulum).Length
Write-Output "INDIRILDI=$boyut"
if ($boyut -lt 300000000) { throw "Kurulum boyutu beklenenden küçük: $boyut" }

$p = Start-Process -FilePath $kurulum -ArgumentList '/S', "/D=$hedef" -Wait -PassThru
Write-Output ("KURULUM_EXIT=" + $p.ExitCode)
$exe = Join-Path $hedef 'Smart Blank PDF.exe'
$exeVar = Test-Path -LiteralPath $exe
Write-Output ("EXE_VAR=" + $exeVar)
if ($p.ExitCode -ne 0 -or -not $exeVar) { throw 'Kurulum başarısız.' }
$s = Get-AuthenticodeSignature -LiteralPath $exe
Write-Output ("IMZA=" + $s.Status + " " + $s.SignerCertificate.Subject)

$cikti = Join-Path $env:RUNNER_TEMP 'sbp-duman-out.txt'
$hata = Join-Path $env:RUNNER_TEMP 'sbp-duman-err.txt'
Remove-Item -LiteralPath $cikti, $hata -ErrorAction SilentlyContinue
$dp = Start-Process -FilePath $exe -ArgumentList '--duman-testi' -RedirectStandardOutput $cikti -RedirectStandardError $hata -PassThru -NoNewWindow
if (-not $dp.WaitForExit(300000)) {
  try { $dp.Kill() } catch {}
  throw 'Duman testi zaman aşımına uğradı.'
}
$dp.WaitForExit()
$satirlar = if (Test-Path -LiteralPath $cikti) { Get-Content -LiteralPath $cikti -Raw -Encoding UTF8 } else { '' }
$satir = ($satirlar -split "`r?`n" | Where-Object { $_.StartsWith('[DUMAN] ') } | Select-Object -First 1)
if (-not $satir) {
  Write-Output 'DUMAN_YOK'
  if ($satirlar) { Write-Output $satirlar.Substring(0, [Math]::Min(1200, $satirlar.Length)) }
  if (Test-Path -LiteralPath $hata) { Write-Output (Get-Content -LiteralPath $hata -Raw) }
  throw 'Duman testi çıktısı yok.'
}
$json = $satir.Substring(8) | ConvertFrom-Json
$kontrol = @(
  'ocrYuklu','ocrTurkce','panoKopru','panoYapistir','panoGorsel','panoHtmlBlok','ocrTxt','ocrDocx',
  'paddleYuklu','paddleGecti','paddleDuzeltme','dilAlmanca','dilRusca','dilGeri','dilOto',
  'dilKirilEl','arapPaddle','pdfOcrKapaliHata','uiPdfOcrKapandi','bosGorselHata',
  'kayitTxt','kayitTaranmis','kayitDocx','kayitTurkceAd','kayitHtml'
)
$hatali = @()
foreach ($k in $kontrol) {
  $deger = $json.$k
  Write-Output ($k + '=' + $deger)
  if ($deger -ne $true) { $hatali += $k }
}
Write-Output ("EKSIK=" + ($hatali -join ','))

try {
  $kaldirici = Get-ChildItem -LiteralPath $hedef -Filter '*ninstall*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($kaldirici) { Start-Process -FilePath $kaldirici.FullName -ArgumentList '/S' -Wait }
} catch {}
if ($hatali.Count -gt 0) { throw ("Başarısız testler: " + ($hatali -join ', ')) }
Write-Output 'IKINCI_BILGISAYAR_TESTI_GECTI'
