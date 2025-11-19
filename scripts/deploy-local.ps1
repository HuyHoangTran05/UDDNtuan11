# Build image locally, load into kind, deploy manifests (local variant)
param(
  [string]$ClusterName = "autoscale"
)

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Write-Error "Docker not running"; exit 1 }
if (-not (Get-Command kind -ErrorAction SilentlyContinue)) { Write-Error "Kind not installed"; exit 1 }

$existing = kind get clusters 2>$null | Where-Object { $_ -eq $ClusterName }
if (-not $existing) {
  Write-Host "Cluster '$ClusterName' does not exist. Run scripts/setup-kind.ps1 first." -ForegroundColor Yellow
  exit 1
}

Write-Host "Building image demo-api:latest" -ForegroundColor Cyan
docker build -t demo-api:latest .
if ($LASTEXITCODE -ne 0) { Write-Error "Image build failed"; exit 1 }

Write-Host "Loading image into kind" -ForegroundColor Cyan
kind load docker-image demo-api:latest --name $ClusterName
if ($LASTEXITCODE -ne 0) { Write-Error "Kind image load failed"; exit 1 }

Write-Host "Applying namespace"
kubectl apply -f k8s/namespace.yaml | Out-Null

Write-Host "Applying local deployment"
kubectl apply -f k8s/deployment-local.yaml | Out-Null

Write-Host "Applying service"
kubectl apply -f k8s/service.yaml | Out-Null

Write-Host "Applying HPA"
kubectl apply -f k8s/hpa.yaml | Out-Null

Write-Host "Listing pods"
kubectl get pods -n autoscale-demo
Write-Host "Listing HPA"
kubectl get hpa -n autoscale-demo

Write-Host "Starting port-forward -> http://localhost:8080" -ForegroundColor Green
Start-Process -FilePath powershell -ArgumentList "-NoLogo","-Command","kubectl port-forward -n autoscale-demo svc/demo-api-svc 8080:80"