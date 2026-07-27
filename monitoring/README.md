# Stack de Observabilidad para DataHub

Stack completo de monitoreo y observabilidad para DataHub con Prometheus, Grafana, Loki y Alertmanager.

---

## 📊 Componentes

| Componente | Puerto | Propósito |
|------------|--------|-----------|
| **Prometheus** | 9090 | Recolección y almacenamiento de métricas |
| **Grafana** | 3000 | Visualización de métricas y logs |
| **Loki** | 3100 | Agregación de logs |
| **Promtail** | - | Recolector de logs (envía a Loki) |
| **Alertmanager** | 9093 | Gestión de alertas |
| **cAdvisor** | 8080 | Métricas de contenedores Docker |
| **Node Exporter** | 9100 | Métricas del host (CPU, RAM, disco) |

---

## 🚀 Quick Start

### 1. Prerequisitos

Asegurate que DataHub esté corriendo:

```bash
docker ps | grep datahub
```

Deberías ver contenedores como `datahub-gms`, `datahub-frontend-react`, `opensearch`, `mysql`, `kafka-broker`.

### 2. Levantar el stack de monitoreo

```bash
cd monitoring
docker compose up -d
```

### 3. Verificar que todo arrancó

```bash
docker compose ps
```

Todos los contenedores deberían estar en estado `Up`.

### 4. Acceder a las UIs

- **Grafana**: http://localhost:3000
  - Usuario: `admin`
  - Contraseña: `datahub123`
  
- **Prometheus**: http://localhost:9090
  - Verificar targets en http://localhost:9090/targets
  
- **Alertmanager**: http://localhost:9093
  
- **cAdvisor**: http://localhost:8080

---

## 📈 Dashboards de Grafana

### Dashboard incluido: DataHub Overview

Al acceder a Grafana, encontrarás el dashboard **DataHub Overview** que muestra:

- ✅ Estado de Frontend y GMS (up/down)
- 📊 CPU usage por contenedor
- 💾 Memoria usage por contenedor
- 🌐 Network I/O (TX/RX)
- 💿 Disk usage del host

### Crear dashboards adicionales

Grafana incluye datasources pre-configurados:
- **Prometheus** (métricas)
- **Loki** (logs)

Podés crear dashboards personalizados o importar desde [grafana.com/dashboards](https://grafana.com/grafana/dashboards/).

Dashboards recomendados:
- **Docker and System Monitoring** (ID: 179)
- **Node Exporter Full** (ID: 1860)
- **Loki Dashboard** (ID: 12611)

---

## 🔔 Alertas

### Alertas configuradas

El stack incluye 20+ reglas de alerting en `prometheus/alerts.yml`:

**Disponibilidad:**
- DataHubServiceDown
- PrometheusDown

**Recursos:**
- HighCPUUsage / CriticalCPUUsage
- HighMemoryUsage / CriticalMemoryUsage
- HighDiskUsage / CriticalDiskUsage

**Contenedores:**
- ContainerRestarting
- ContainerOOMKilled

**DataHub específicas:**
- DataHubGMSHighLatency
- DataHubGMSHighErrorRate
- HostHighCPU / HostHighMemory

### Ver alertas activas

- Prometheus: http://localhost:9090/alerts
- Alertmanager: http://localhost:9093

### Configurar notificaciones

Editar `alertmanager/alertmanager.yml` para agregar:

**Slack:**
```yaml
slack_configs:
  - api_url: 'https://hooks.slack.com/services/YOUR/WEBHOOK/URL'
    channel: '#datahub-alerts'
    title: '{{ .GroupLabels.alertname }}'
    text: '{{ range .Alerts }}{{ .Annotations.description }}{{ end }}'
```

**Email:**
```yaml
email_configs:
  - to: 'oncall@example.com'
    from: 'alertmanager@example.com'
    smarthost: 'smtp.gmail.com:587'
    auth_username: 'your-email@gmail.com'
    auth_password: 'your-app-password'
```

Después de editar:
```bash
docker compose restart alertmanager
```

---

## 📋 Logs con Loki

### Ver logs en Grafana

1. Ir a Grafana → Explore
2. Seleccionar datasource **Loki**
3. Query example: `{service="datahub-gms"}`

### Queries útiles

```logql
# Logs del GMS con errores
{service="datahub-gms"} |= "ERROR"

# Logs del Frontend en las últimas 5 minutos
{service="datahub-frontend-react"} |~ "error|exception" [5m]

# Logs de OpenSearch
{service="opensearch"} |= "shard"

# Todos los contenedores de DataHub
{job="docker", service=~"datahub-.*"}
```

### Retention

Los logs se retienen por **30 días** (configurable en `loki/loki-config.yml`).

---

## 🔧 Métricas Disponibles

### Métricas de contenedores (cAdvisor)

```promql
# CPU usage
rate(container_cpu_usage_seconds_total{name=~"datahub-.*"}[5m])

# Memoria
container_memory_usage_bytes{name=~"datahub-.*"}

# Network I/O
rate(container_network_receive_bytes_total{name=~"datahub-.*"}[5m])
rate(container_network_transmit_bytes_total{name=~"datahub-.*"}[5m])

# Restarts
container_last_seen{name=~"datahub-.*"}
```

### Métricas del host (Node Exporter)

```promql
# CPU
100 - (avg(irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# Memoria
(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100

# Disco
(1 - (node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"})) * 100

# Inodes
node_filesystem_files_free{mountpoint="/"} / node_filesystem_files{mountpoint="/"}
```

### Métricas de DataHub (Spring Boot Actuator)

```promql
# Latencia GMS (p95)
histogram_quantile(0.95, rate(http_server_requests_seconds_bucket{job="datahub-gms"}[5m]))

# Error rate
rate(http_server_requests_seconds_count{job="datahub-gms",status=~"5.."}[5m])

# Request rate
rate(http_server_requests_seconds_count{job="datahub-gms"}[5m])
```

---

## 🛠️ Troubleshooting

### Prometheus no scrape métricas de DataHub

**Problema:** Targets en estado `DOWN` en http://localhost:9090/targets

**Solución:**

1. Verificar que DataHub está en la misma red Docker:
```bash
docker network ls
docker network inspect datahub_datahub_network
```

2. Verificar que GMS expone métricas:
```bash
curl http://localhost:8080/actuator/prometheus
```

3. Si GMS no expone métricas, agregá en el docker-compose de DataHub:
```yaml
environment:
  - SPRING_BOOT_ACTUATOR_PROMETHEUS_ENABLED=true
```

### Loki no recibe logs

**Problema:** No se ven logs en Grafana → Explore → Loki

**Solución:**

1. Verificar que Promtail está corriendo:
```bash
docker compose ps promtail
```

2. Verificar logs de Promtail:
```bash
docker compose logs promtail
```

3. Verificar que puede acceder al socket de Docker:
```bash
docker exec -it monitoring-promtail ls -la /var/run/docker.sock
```

### Alertmanager no envía notificaciones

**Problema:** Alertas activas pero no llegan notificaciones

**Solución:**

1. Verificar configuración de receivers:
```bash
docker compose exec alertmanager amtool config show
```

2. Verificar que las alertas llegaron a Alertmanager:
```bash
curl http://localhost:9093/api/v2/alerts
```

3. Ver logs de Alertmanager:
```bash
docker compose logs alertmanager | grep -i "notify"
```

---

## 📚 Queries de Ejemplo para Debugging

### ¿DataHub está saludable?

```promql
# Todos los servicios up
up{job=~"datahub-.*"}

# CPU < 80%
rate(container_cpu_usage_seconds_total{name=~"datahub-.*"}[5m]) < 0.8

# Memoria < 80%
(container_memory_usage_bytes{name=~"datahub-.*"} / container_spec_memory_limit_bytes{name=~"datahub-.*"}) < 0.8

# Disco > 20% libre
(node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) > 0.2
```

### ¿Hay problemas de performance?

```promql
# Latencia alta (> 1s)
histogram_quantile(0.95, rate(http_server_requests_seconds_bucket{job="datahub-gms"}[5m])) > 1

# Error rate > 1%
rate(http_server_requests_seconds_count{job="datahub-gms",status=~"5.."}[5m]) / rate(http_server_requests_seconds_count{job="datahub-gms"}[5m]) > 0.01

# Contenedores reiniciando
changes(container_last_seen{name=~"datahub-.*"}[10m]) > 0
```

---

## 🧹 Mantenimiento

### Limpiar datos antiguos

```bash
# Detener el stack
docker compose down

# Eliminar volúmenes (CUIDADO: borra todas las métricas/logs)
docker volume rm monitoring_prometheus-data
docker volume rm monitoring_grafana-data
docker volume rm monitoring_loki-data
docker volume rm monitoring_alertmanager-data

# Levantar de nuevo
docker compose up -d
```

### Backup de configuración de Grafana

```bash
# Exportar dashboards
docker exec monitoring-grafana grafana-cli dashboards export

# Backup manual
docker compose exec grafana tar czf /tmp/grafana-backup.tar.gz /var/lib/grafana
docker cp monitoring-grafana:/tmp/grafana-backup.tar.gz ./grafana-backup-$(date +%Y%m%d).tar.gz
```

---

## 🎓 Mejoras Futuras

- [ ] MySQL Exporter para métricas de la base de datos
- [ ] Kafka Exporter para métricas de Kafka
- [ ] OpenSearch Exporter para métricas de búsqueda
- [ ] Distributed tracing con Jaeger
- [ ] Service mesh con Istio para observabilidad avanzada
- [ ] Logs estructurados en JSON para mejor parsing
- [ ] Dashboards de SLI/SLO

---

## 📖 Referencias

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [Loki Documentation](https://grafana.com/docs/loki/)
- [cAdvisor on GitHub](https://github.com/google/cadvisor)
- [Node Exporter on GitHub](https://github.com/prometheus/node_exporter)
