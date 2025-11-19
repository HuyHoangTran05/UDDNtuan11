# Monitoring Setup (Prometheus & Grafana)

## Option 1: Managed Cloud Services
- AKS: Use Azure Monitor / Container Insights (enabled via portal or `az aks enable-addons --addons monitoring`).
- EKS: Use CloudWatch Container Insights (install AWS CloudWatch agent + Fluent Bit). Quick start: https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Container-Insights-setup-EKS.html
- GKE: Use Cloud Operations (pre-integrated). Metrics auto-available in Google Cloud console.

These managed options reduce operational overhead; HPA using CPU metrics works out-of-the-box once `metrics-server` is present (already deployed by default in many managed clusters).

## Option 2: Self-Managed Prometheus Stack (Helm)
Prereqs: Helm installed, cluster access, `metrics-server` deployed.

```powershell
# Add repos
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

# Install kube-prometheus-stack (includes Prometheus, Alertmanager, Grafana, node exporters)
helm install monitoring prometheus-community/kube-prometheus-stack `
  --namespace monitoring --create-namespace `
  -f k8s/prometheus-values.yaml
```

After install:
```powershell
kubectl get pods -n monitoring
kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80
```
Login Grafana (default admin/prom-operator or admin/prometheus depending on chart version). Change password immediately.

Import dashboards:
- Kubernetes / Compute Resources / Namespace (Pod & Node)
- Kubelet / Use (CPU, memory)
- HPA dashboard (create custom panel using `kube_hpa_status_current_replicas` and `kube_hpa_spec_max_replicas`).

## Metrics for Autoscaling Analysis
Key PromQL queries:
- `rate(container_cpu_usage_seconds_total{namespace="autoscale-demo"}[2m])`
- `sum by (pod) (container_memory_working_set_bytes{namespace="autoscale-demo"})`
- `kube_pod_container_resource_requests_cpu_cores{namespace="autoscale-demo"}`
- `kube_hpa_status_desired_replicas{namespace="autoscale-demo"}`

Correlate load test timestamps with replica count changes and CPU saturation.

## Alert Examples (Optional)
Create alert: CPU usage > 80% for all pods for 5m without scaling:
```yaml
expr: avg(rate(container_cpu_usage_seconds_total{namespace="autoscale-demo"}[5m])) by (pod) > 0.8
for: 5m
labels:
  severity: warning
annotations:
  description: High sustained CPU without HPA response.
```

## Cleanup
```powershell
helm uninstall monitoring -n monitoring
kubectl delete ns monitoring
```
