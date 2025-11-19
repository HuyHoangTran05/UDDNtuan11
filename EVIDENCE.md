# Hướng Dẫn Thu Thập Chứng Cứ Hoàn Thành (Evidence Guide)

Mục tiêu: Chứng minh đã triển khai ứng dụng container lên K8s, giám sát hoạt động, và đánh giá autoscaling bằng tải JMeter.

## 1. Danh sách chứng cứ cần thu thập
1. Ảnh / log build & push image container.
2. `kubectl apply` các manifest + danh sách `pods`, `services`, `hpa` sau khi triển khai.
3. Kiểm tra endpoint: ảnh/chụp màn hình `curl /health` trả về ok.
4. Dashboard Grafana (CPU pod, HPA replicas) trước & trong tải.
5. Kết quả HPA thay đổi replicas (log thời gian + số lượng).
6. File kết quả JMeter `load-test-results.csv`.
7. Biểu đồ hoặc bảng phân tích thời gian phản ứng scaling.
8. (Tuỳ chọn) Node mới xuất hiện nếu có cluster autoscaler.

## 2. Quy trình thực hiện
### 2.1 Build & Push
```powershell
docker build -t demo-api:latest .
docker tag demo-api:latest <YOUR_REGISTRY>/demo-api:latest
docker push <YOUR_REGISTRY>/demo-api:latest
```
Chụp màn hình terminal thành công.

### 2.2 Triển khai K8s
```powershell
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/hpa.yaml
kubectl get pods -n autoscale-demo
kubectl get hpa -n autoscale-demo
```
Chụp kết quả hiển thị replicas ban đầu.

### 2.3 Kiểm tra ứng dụng
```powershell
kubectl port-forward -n autoscale-demo svc/demo-api-svc 8080:80
curl http://localhost:8080/health
curl http://localhost:8080/cpu-burn?seconds=2
```

### 2.4 Bật Monitoring (nếu tự cài)
Xem `k8s/monitoring.md`. Chụp dashboard chính trước khi test.

### 2.5 Chạy tải JMeter
```powershell
cd load-test
powershell -ExecutionPolicy Bypass -File .\run-test.ps1 -BaseUrl http://localhost:8080 -Threads 50 -Ramp 30 -Duration 600 -Seconds 2
```
Thu thập file `load-test-results.csv`.

### 2.6 Ghi lại HPA & CPU liên tục
Dùng script `load-test/observe-hpa.ps1` (sẽ tạo) để log thời gian.
```powershell
powershell -ExecutionPolicy Bypass -File .\load-test\observe-hpa.ps1 -Namespace autoscale-demo -HpaName demo-api-hpa -IntervalSec 15 -DurationSec 600 -OutFile hpa-log.csv
```

### 2.7 Thu thập Prometheus Metrics (tuỳ chọn)
PromQL:
- Desired replicas: `kube_hpa_status_desired_replicas{hpa="demo-api-hpa", namespace="autoscale-demo"}`
- CPU usage per pod: `rate(container_cpu_usage_seconds_total{namespace="autoscale-demo"}[2m])`
Export CSV hoặc chụp đồ thị.

## 3. Phân tích dữ liệu
Tính:
- Thời gian phản ứng: `t(desiredReplicas tăng lần đầu) - t(bắt đầu tải)`.
- Tốc độ mở rộng: (replicas cuối - replicas đầu) / (phút).
- Mức CPU khi trigger: CPU trung bình các pod ngay trước lần tăng đầu.

## 4. Tổng hợp báo cáo
Cấu trúc đề xuất:
1. Mô tả môi trường (Cluster loại, node size).
2. Thông số HPA (min, max, target CPU%).
3. Kịch bản tải (Threads, ramp, duration, endpoint test).
4. Timeline scaling + bảng số liệu (từ `hpa-log.csv`).
5. Đồ thị CPU vs replicas (ảnh Grafana / Excel).
6. Đánh giá: có đáp ứng mục tiêu? điểm cần cải thiện.
7. Đề xuất tuning (target CPU, resources requests, thêm custom metrics).

## 5. Checklist Nhanh
| Mục | Đã có? |
|-----|--------|
| Image build & push log |  |
| Manifests áp dụng |  |
| Pods chạy ổn |  |
| Health endpoint OK |  |
| HPA tạo & hiển thị |  |
| Log scaling (CSV) |  |
| Kết quả JMeter |  |
| Ảnh dashboard CPU/HPA |  |
| Phân tích reaction time |  |
| Báo cáo PDF/MD |  |

## 6. Mẹo
- Nếu replicas không tăng: tăng giá trị `Threads` hoặc `Seconds`.
- Giảm `averageUtilization` nếu CPU không đủ cao.
- Đảm bảo `requests.cpu` không quá lớn (khiến % sử dụng thấp).

## 7. Cleanup
```powershell
kubectl delete ns autoscale-demo
helm uninstall monitoring -n monitoring
```

Hoàn thành checklist = chứng minh triển khai và đánh giá autoscaling thành công.
