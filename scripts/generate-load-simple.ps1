# Simple load generator without JMeter: concurrent curl to /cpu-burn
param(
  [string]$BaseUrl = "http://localhost:8080",
  [int]$Concurrent = 40,
  [int]$DurationSec = 300,
  [int]$WorkSeconds = 2
)

if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue)) {
  Write-Host "curl.exe not found; will use Invoke-WebRequest" -ForegroundColor Yellow
}

$end = (Get-Date).AddSeconds($DurationSec)
Write-Host "Starting load with $Concurrent threads for $DurationSec seconds..." -ForegroundColor Cyan

while ((Get-Date) -lt $end) {
  for ($i=0; $i -lt $Concurrent; $i++) {
    Start-Job -ScriptBlock {
      param($u,$s)
      try { Invoke-WebRequest -Uri "$u/cpu-burn?seconds=$s" -TimeoutSec 15 | Out-Null } catch {}
    } -ArgumentList $BaseUrl,$WorkSeconds | Out-Null
  }
  Start-Sleep -Seconds 2
  Get-Job | Receive-Job -ErrorAction SilentlyContinue | Out-Null
  Get-Job | Remove-Job -Force
}

Write-Host "Load complete" -ForegroundColor Green