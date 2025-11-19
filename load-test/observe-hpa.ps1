param(
  [string]$Namespace = "autoscale-demo",
  [string]$HpaName = "demo-api-hpa",
  [int]$IntervalSec = 15,
  [int]$DurationSec = 600,
  [string]$OutFile = "hpa-log.csv"
)

if (-not (Get-Command kubectl -ErrorAction SilentlyContinue)) {
  Write-Error "kubectl not found in PATH"; exit 1
}

$endTime = (Get-Date).AddSeconds($DurationSec)
$rows = @()
Write-Host "Logging HPA + Pod CPU every $IntervalSec s for $DurationSec s -> $OutFile"

while ((Get-Date) -lt $endTime) {
  try {
    $hpaJson = kubectl get hpa $HpaName -n $Namespace -o json | ConvertFrom-Json
    $current = $hpaJson.status.currentReplicas
    $desired = $hpaJson.status.desiredReplicas
    $min = $hpaJson.spec.minReplicas
    $max = $hpaJson.spec.maxReplicas
    $target = ($hpaJson.spec.metrics | Where-Object {$_.resource.name -eq 'cpu'}).resource.target.averageUtilization

    # Pod CPU via kubectl top
    $podTop = kubectl top pods -n $Namespace --no-headers 2>$null | ForEach-Object {
      $parts = $_ -split '\s+'
      if ($parts.Length -ge 3) { [PSCustomObject]@{ Pod=$parts[0]; CPUm=$parts[1]; Mem=$parts[2] } }
    }

    $cpuMilliTotal = 0
    $podCount = 0
    foreach ($p in $podTop) {
      # CPU format might be '5m'
      if ($p.CPUm -match 'm$') {
        $val = [int]($p.CPUm -replace 'm','')
      } else { # core value -> convert to milli
        $val = [double]$p.CPUm * 1000
      }
      $cpuMilliTotal += $val
      $podCount += 1
    }
    if ($podCount -gt 0) {
      $avgCpuMilli = [math]::Round($cpuMilliTotal / $podCount,2)
    } else { $avgCpuMilli = 0 }

    $timestamp = (Get-Date).ToString('o')
    $rows += [PSCustomObject]@{
      Timestamp = $timestamp
      CurrentReplicas = $current
      DesiredReplicas = $desired
      MinReplicas = $min
      MaxReplicas = $max
      TargetCPUUtilizationPercent = $target
      AvgPodCpuMilli = $avgCpuMilli
      PodCount = $podCount
    }
    Write-Host "[$timestamp] cur=$current desired=$desired avgCPU(milli)=$avgCpuMilli pods=$podCount"
  } catch {
    Write-Warning "Failed to query HPA/pods: $_"
  }
  Start-Sleep -Seconds $IntervalSec
}

$rows | Export-Csv -NoTypeInformation -Path $OutFile
Write-Host "Saved log to $OutFile"
