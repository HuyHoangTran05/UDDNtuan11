# Creates a local kind cluster and installs metrics-server
param(
  [string]$ClusterName = "autoscale"
)

if (-not (Get-Command kind -ErrorAction SilentlyContinue)) {
  Write-Host "Kind not installed. Install: winget install Kind.Kind" -ForegroundColor Yellow
  exit 1
}
if (-not (Get-Command kubectl -ErrorAction SilentlyContinue)) {
  Write-Host "kubectl not installed. Install: winget install Kubernetes.kubectl" -ForegroundColor Yellow
  exit 1
}

$existing = kind get clusters 2>$null | Where-Object { $_ -eq $ClusterName }
if ($existing) {
  Write-Host "Cluster '$ClusterName' already exists -> skip create." -ForegroundColor Yellow
  Write-Host "Delete to recreate: kind delete cluster --name $ClusterName" -ForegroundColor DarkYellow
} else {
  Write-Host "Creating kind cluster '$ClusterName'..."
  kind create cluster --name $ClusterName
  if ($LASTEXITCODE -ne 0) { Write-Error "Failed to create cluster"; exit 1 }
}

Write-Host "Ensuring metrics-server is installed..."
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml | Out-Null

Write-Host "Waiting 30s for metrics-server to become ready..."
Start-Sleep -Seconds 30
kubectl get deployment metrics-server -n kube-system

Write-Host "Local cluster ready." -ForegroundColor Green