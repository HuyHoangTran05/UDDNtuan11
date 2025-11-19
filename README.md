# Kubernetes Autoscaling Demo (FastAPI + HPA + Monitoring + JMeter)

Ngôn ngữ: VI / EN

## 1. Mục tiêu / Goals
- Triển khai ứng dụng container đơn giản lên Kubernetes (cloud hoặc local)
- Giám sát hoạt động cụm: CPU, Memory, trạng thái HPA
- Đánh giá khả năng autoscaling bằng tải giả lập (JMeter)

## 2. Ứng dụng / Application
FastAPI cung cấp endpoint:
- `/health` kiểm tra tình trạng
- `/cpu-burn?seconds=2` tạo tải CPU nhân tạo để kích hoạt autoscale

## 3. Build Container
```powershell
# Tại root project
docker build -t demo-api:latest .
# Tag lên registry (ví dụ Azure Container Registry, ECR, GCR)
# Azure: az acr login --name <acrName>
docker tag demo-api:latest <YOUR_REGISTRY>/demo-api:latest
docker push <YOUR_REGISTRY>/demo-api:latest
```
Cập nhật trường `image:` trong `k8s/deployment.yaml`.

### 3.1 Lựa chọn Registry / Registry Options
`<YOUR_REGISTRY>` là prefix tên registry + repo của bạn. Một số ví dụ phổ biến:

| Nền tảng | Cú pháp image | Ghi chú đăng nhập |
|----------|----------------|-------------------|
| Docker Hub | `docker.io/<username>/demo-api:latest` | `docker login` (username + password hoặc PAT) |
| GitHub Container Registry (GHCR) | `ghcr.io/<user_or_org>/demo-api:latest` | Tạo PAT có scope `write:packages`, `docker login ghcr.io -u <user> -p <PAT>` |
| Azure Container Registry (ACR) | `<acrName>.azurecr.io/demo-api:latest` | `az acr login --name <acrName>` |
| AWS ECR | `<account>.dkr.ecr.<region>.amazonaws.com/demo-api:latest` | `aws ecr get-login-password | docker login --username AWS --password-stdin <account>.dkr.ecr.<region>.amazonaws.com` |
| GCR (GCP) | `gcr.io/<project-id>/demo-api:latest` | `gcloud auth configure-docker` |
| Artifact Registry (GCP) | `<region>-docker.pkg.dev/<project-id>/<repo>/demo-api:latest` | Bật Artifact Registry API + `gcloud auth configure-docker <region>-docker.pkg.dev` |

Ví dụ Azure ACR:
```powershell
az acr create -n myacr123 -g k8s-demo-rg --sku Basic
az acr login --name myacr123
docker tag demo-api:latest myacr123.azurecr.io/demo-api:latest
docker push myacr123.azurecr.io/demo-api:latest
```
Sau đó sửa trong `k8s/deployment.yaml`:
```yaml
image: myacr123.azurecr.io/demo-api:latest
```

Ví dụ AWS ECR:
```powershell
aws ecr create-repository --repository-name demo-api
aws ecr get-login-password --region ap-southeast-1 | docker login --username AWS --password-stdin <account>.dkr.ecr.ap-southeast-1.amazonaws.com
docker tag demo-api:latest <account>.dkr.ecr.ap-southeast-1.amazonaws.com/demo-api:latest
docker push <account>.dkr.ecr.ap-southeast-1.amazonaws.com/demo-api:latest
```

Nếu registry private cần tạo `imagePullSecret`:
```powershell
kubectl create secret docker-registry regcred \n  --docker-server=<REGISTRY_SERVER> \n  --docker-username=<USERNAME> \n  --docker-password=<PASSWORD_OR_TOKEN> \n  --docker-email=<EMAIL> -n autoscale-demo
```
Thêm vào Pod spec trong `deployment.yaml`:
```yaml
spec:
	imagePullSecrets:
		- name: regcred
```

## 4. Chuẩn bị Cluster (AKS ví dụ)
```powershell
# Azure example
az group create -n k8s-demo-rg -l southeastasia
az aks create -g k8s-demo-rg -n aks-demo --node-count 3 --enable-addons monitoring --enable-cluster-autoscaler --min-count 3 --max-count 6 --generate-ssh-keys
az aks get-credentials -g k8s-demo-rg -n aks-demo
```
EKS/GKE tương tự (dùng eksctl hoặc gcloud).

## 5. Đảm bảo metrics-server
Managed clusters thường có sẵn. Kiểm tra:
```powershell
kubectl get deployment metrics-server -n kube-system
```
Nếu thiếu:
```powershell
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

## 6. Triển khai App + HPA
```powershell
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/hpa.yaml

kubectl get pods -n autoscale-demo
kubectl get hpa -n autoscale-demo
```

## 7. Expose / Truy cập
Tạo thêm Service `LoadBalancer` (tùy cloud) hoặc port-forward:
```powershell
kubectl port-forward -n autoscale-demo svc/demo-api-svc 8080:80
curl http://localhost:8080/health
```

## 8. Giám sát / Monitoring
Xem `k8s/monitoring.md` cho hướng dẫn Prometheus & Grafana (Helm) hoặc tận dụng dịch vụ managed.
Lệnh nhanh Prometheus stack:
```powershell
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm install monitoring prometheus-community/kube-prometheus-stack -n monitoring --create-namespace -f k8s/prometheus-values.yaml
kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80
```
Grafana Dashboard: xem replica HPA và CPU Pod.

### 8.1 Sử dụng Grafana Cloud
Bạn có thể dùng Grafana Cloud thay vì tự host Grafana + Prometheus. Các bước:
1. Tạo stack (Metrics, Logs) trên Grafana Cloud -> nhận `prometheus remote_write` URL, `username` và `API key`.
2. Cài Grafana Agent (Helm chart) để gửi metrics/logs lên cloud.
```powershell
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update
helm install grafana-agent grafana/agent -n monitoring --create-namespace -f k8s/grafana-cloud-agent-values.yaml
```
3. HPA vẫn dùng `metrics-server` nội bộ (không cần Prometheus cho CPU basic). Prometheus/Grafana Cloud giúp bạn quan sát sâu hơn.
4. Tạo dashboard trên Grafana Cloud: sử dụng metric `kube_hpa_status_desired_replicas` nếu bạn scrape kube-state-metrics; nếu không, vẫn có thể xem CPU Pod qua cAdvisor metrics.

Lưu ý: Nếu chỉ cần HPA CPU autoscale cơ bản -> Không bắt buộc Prometheus. Grafana Cloud hữu ích cho logging & phân tích dài hạn.

Tích hợp custom metrics cho HPA (ví dụ requests/second) sẽ cần Prometheus Adapter hoặc KEDA với nguồn metrics / events khác.

## 9. Tải giả lập với JMeter
Cài JMeter (download hoặc winget):
```powershell
winget install Apache.JMeter
```
Chạy test plan:
```powershell
cd load-test
# Điều chỉnh BaseUrl nếu dùng port-forward
powershell -ExecutionPolicy Bypass -File .\run-test.ps1 -BaseUrl http://localhost:8080 -Threads 50 -Ramp 30 -Duration 600 -Seconds 2
```
Trong khi chạy:
```powershell
kubectl get hpa demo-api-hpa -n autoscale-demo -w
kubectl top pods -n autoscale-demo
```
Kỳ vọng: CPU tăng -> HPA tăng replicas (tối đa 10) trong vài phút.

## 10. Phân tích / Analysis
Ghi lại thời điểm:
- Bắt đầu tải
- Lần đầu HPA thay đổi `DESIRED` replicas
- Đạt replica tối đa / ổn định

Tính các chỉ số:
- Thời gian phản ứng HPA (reaction time)
- Tốc độ tăng (replicas/minute)
- Mức CPU trung bình khi scaling bắt đầu (trigger threshold)
- Sử dụng PromQL ví dụ: `kube_hpa_status_desired_replicas` + `rate(container_cpu_usage_seconds_total{namespace="autoscale-demo"}[2m])`

## 11. Tối ưu / Tuning
- Điều chỉnh `averageUtilization` trong `hpa.yaml` (ví dụ 60 -> 50)
- Sử dụng `autoscaling/v2` cho nhiều metrics (thêm memory, custom metrics)
- Giảm `requests` nếu Pod bị over-provisioned

## 12. Cluster Autoscaler (tuỳ chọn)
Nếu muốn mở rộng node khi Pod pending:
- AKS: bật khi tạo (`--enable-cluster-autoscaler --min-count X --max-count Y`)
- EKS/GKE: thiết lập node group autoscaling.
Quan sát: `kubectl get nodes` và sự xuất hiện node mới.

## 13. Dọn dẹp / Cleanup
```powershell
kubectl delete ns autoscale-demo
helm uninstall monitoring -n monitoring
az group delete -n k8s-demo-rg --yes --no-wait
```

## 14. Sự cố phổ biến / Common Issues
| Issue | Nguyên nhân | Giải pháp |
|-------|-------------|-----------|
| HPA không tăng replicas | Thiếu metrics-server hoặc CPU không đạt ngưỡng | Kiểm tra metrics-server, tăng tải, hạ target |
| Pod OOMKilled | Thiếu memory limit hợp lý | Tăng `resources.limits.memory` |
| Chậm phản ứng scaling | Threshold quá cao hoặc minReplicas thấp | Giảm ngưỡng hoặc tăng minReplicas |
| Không pull image | Sai registry / chưa login | Đảm bảo push & imagePullSecret nếu private |

## 15. Mở rộng tiếp / Next Steps
- Thêm custom metrics (Prometheus Adapter)
- Thử KEDA cho event-driven scaling
- Thử stress memory I/O để test scaling đa chiều

Chúc bạn triển khai thành công / Happy Scaling!
