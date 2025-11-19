# Requires JMeter in PATH or set JMETER_HOME
param(
  [string]$BaseUrl = "http://localhost:8080",
  [int]$Threads = 50,
  [int]$Ramp = 30,
  [int]$Duration = 600,
  [int]$Seconds = 2
)

$plan = Join-Path $PSScriptRoot 'demo-plan.jmx'
if (-not (Test-Path $plan)) { Write-Error "Missing demo-plan.jmx"; exit 1 }

# Update variables for non-cluster local runs by overriding BASE_URL
$jmeterCmd = "jmeter -n -t `"$plan`" -JBASE_URL=$BaseUrl -JSECONDS=$Seconds -JThreads=$Threads -JRamp=$Ramp -JDuration=$Duration -l load-test-results.csv"
Write-Host "Running: $jmeterCmd"
Invoke-Expression $jmeterCmd
Write-Host "Done. Results in load-test-results.csv"
