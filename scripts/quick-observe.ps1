# Quick observe HPA (prints every 15s)
param(
  [string]$Namespace = "autoscale-demo",
  [string]$HpaName = "demo-api-hpa",
  [int]$Interval = 15,
  [int]$Rounds = 40
)

for ($i=0; $i -lt $Rounds; $i++) {
  try {
    $hpa = kubectl get hpa $HpaName -n $Namespace -o json | ConvertFrom-Json
    $cur = $hpa.status.currentReplicas
    $des = $hpa.status.desiredReplicas
    $target = ($hpa.spec.metrics | Where-Object {$_.resource.name -eq 'cpu'}).resource.target.averageUtilization
    Write-Host "[$(Get-Date -Format HH:mm:ss)] current=$cur desired=$des targetCPU=$target" -ForegroundColor Cyan
  } catch { Write-Warning "Không đọc được HPA" }
  Start-Sleep -Seconds $Interval
}
