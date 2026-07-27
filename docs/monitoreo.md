# Observabilidad en DataHub

Guía completa de monitoreo y observabilidad para DataHub usando Prometheus, Grafana, Loki y Alertmanager.

---

## 🎯 Objetivos

1. **Visibilidad completa** — Ver qué está pasando en tiempo real
2. **Detección proactiva** — Alertas antes de que los usuarios reporten problemas
3. **Debugging eficiente** — Correlacionar métricas, logs y eventos
4. **Capacity planning** — Entender patrones de uso y planificar crecimiento

---

## 📊 Stack de Observabilidad

### Componentes

| Componente | Propósito | Puerto | URL |
|------------|-----------|--------|-----|
| **Prometheus** | Time-series database para métricas | 9090 | http://localhost:9090 |
| **Grafana** | Dashboards y visualización | 3000 | http://localhost:3000 |
| **Loki** | Agregación de logs | 3100 | http://localhost:3100 |
| **Promtail** | Recolector de logs | - | - |
| **Alertmanager** | Routing de alertas | 9093 | http://localhost:9093 |
| **cAdvisor** | Métricas de contenedores | 8080 | http://localhost:8080 |
| **Node Exporter** | Métricas del host | 9100 | http://localhost:9100 |

### Arquitectura

```
┌─────────────────────────────────────────────────┐
│                   Grafana                       │
│         (Dashboards + Visualización)            │
└──────────────┬─────────────┬────────────────────┘
               │             │
       ┌───────▼─────┐   ┌───▼────────┐
       │ Prometheus  │   │    Loki    │
       │  (Métricas) │   │   (Logs)   │
       └─────┬───────┘   └─────┬──────┘
             │                 │
    ┌────────┼─────────┐       │
    ▼        ▼         ▼       ▼
┌────────┐ ┌────┐  ┌──────┐ ┌────────┐
│cAdvisor│ │Node│  │DataHub│ │Promtail│
│        │ │Exp.│  │  GMS  │ │        │
└────────┘ └────┘  └──────┘ └────────┘
    │        │        │         │
    └────────┴────────┴─────────┘
              │
       Docker Containers
```

---

## 🚀 Instalación

### Prerequisitos

- DataHub corriendo en Docker
- Docker Compose instalado
- 2 GB RAM adicionales para el stack de monitoreo

### Paso 1: Levantar el stack

```bash
cd monitoring
docker compose up -d
```

### Paso 2: Verificar estado

```bash
docker compose ps
```

Todos los servicios deben estar en estado `Up (healthy)`.

### Paso 3: Acceder a Grafana

1. Abrir http://localhost:3000
2. Login:
   - Usuario: `admin`
   - Contraseña: `datahub123`
3. Dashboard preconfigurado: **DataHub Overview**

---

## 📈 Métricas Clave

### 1. Métricas de Aplicación (DataHub GMS)

**Fuente:** Spring Boot Actuator (`/actuator/prometheus`)

```promql
# Request rate (req/s)
rate(http_server_requests_seconds_count{job="datahub-gms"}[5m])

# Latencia p50, p95, p99
histogram_quantile(0.50, rate(http_server_requests_seconds_bucket{job="datahub-gms"}[5m]))
histogram_quantile(0.95, rate(http_server_requests_seconds_bucket{job="datahub-gms"}[5m]))
histogram_quantile(0.99, rate(http_server_requests_seconds_bucket{job="datahub-gms"}[5m]))

# Error rate (%)
rate(http_server_requests_seconds_count{job="datahub-gms",status=~"5.."}[5m]) /
rate(http_server_requests_seconds_count{job="datahub-gms"}[5m]) * 100

# JVM Heap usage
jvm_memory_used_bytes{job="datahub-gms",area="heap"} /
jvm_memory_max_bytes{job="datahub-gms",area="heap"} * 100

# GC pause time
rate(jvm_gc_pause_seconds_sum{job="datahub-gms"}[5m])
```

### 2. Métricas de Contenedores (cAdvisor)

**Fuente:** cAdvisor expone métricas de Docker

```promql
# CPU usage por contenedor
rate(container_cpu_usage_seconds_total{name=~"datahub-.*"}[5m]) * 100

# Memoria por contenedor
container_memory_usage_bytes{name=~"datahub-.*"}

# % de memoria usada
(container_memory_usage_bytes{name=~"datahub-.*"} /
 container_spec_memory_limit_bytes{name=~"datahub-.*"}) * 100

# Network I/O
rate(container_network_receive_bytes_total{name=~"datahub-.*"}[5m])
rate(container_network_transmit_bytes_total{name=~"datahub-.*"}[5m])

# Disk I/O
rate(container_fs_reads_bytes_total{name=~"datahub-.*"}[5m])
rate(container_fs_writes_bytes_total{name=~"datahub-.*"}[5m])

# Restarts
changes(container_last_seen{name=~"datahub-.*"}[5m])
```

### 3. Métricas del Host (Node Exporter)

**Fuente:** Node Exporter expone métricas del sistema operativo

```promql
# CPU usage total
100 - (avg(irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# Memoria disponible
node_memory_MemAvailable_bytes

# % memoria usada
(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100

# Disk usage
(1 - (node_filesystem_avail_bytes{mountpoint="/"} /
      node_filesystem_size_bytes{mountpoint="/"})) * 100

# Disk I/O
rate(node_disk_read_bytes_total[5m])
rate(node_disk_written_bytes_total[5m])

# Network traffic
rate(node_network_receive_bytes_total{device!="lo"}[5m])
rate(node_network_transmit_bytes_total{device!="lo"}[5m])

# Load average
node_load1
node_load5
node_load15

# Open file descriptors
node_filefd_allocated
```

---

## 🔍 Logs con Loki

### Queries Básicos

```logql
# Logs de un servicio específico
{service="datahub-gms"}

# Logs con errores
{service="datahub-gms"} |= "ERROR"

# Logs que contienen un patrón
{service="datahub-gms"} |~ "error|exception|failed"

# Logs de todos los servicios DataHub
{job="docker", service=~"datahub-.*"}

# Excluir líneas
{service="datahub-gms"} != "DEBUG"
```

### Queries Avanzados

```logql
# Rate de logs de error por minuto
rate({service="datahub-gms"} |= "ERROR" [1m])

# Top N errores por tipo
topk(10, sum by (level) (rate({service="datahub-gms"}[5m])))

# Logs entre timestamps
{service="datahub-gms"} |= "ERROR" | json | timestamp >= "2026-07-27T10:00:00Z"

# Filtrar por JSON fields (si logs son JSON)
{service="datahub-gms"} | json | level="ERROR" | component="indexing"
```

### Correlación Métricas ↔ Logs

En Grafana, podés hacer click en un punto del gráfico de métricas y saltar a los logs de ese momento.

Configuración (ya incluida en `datasources.yml`):
```yaml
datasources:
  - name: Loki
    type: loki
    jsonData:
      derivedFields:
        - datasourceUid: Prometheus
          matcherRegex: "traceID=(\\w+)"
          name: TraceID
```

---

## 🔔 Alertas

### Alertas Configuradas

Ver todas las reglas en `monitoring/prometheus/alerts.yml`.

#### Criticidad Alta

| Alerta | Condición | Impacto |
|--------|-----------|---------|
| **DataHubServiceDown** | Servicio down > 2 min | Sin acceso a DataHub |
| **CriticalCPUUsage** | CPU > 95% por 3 min | Degradación de performance |
| **CriticalMemoryUsage** | RAM > 95% por 3 min | Riesgo de OOM kill |
| **CriticalDiskUsage** | Disco < 10% libre | Riesgo de crash |
| **ContainerOOMKilled** | OOM kill detectado | Servicio caído |
| **DataHubGMSHighErrorRate** | Error rate > 5% | Usuarios afectados |

#### Criticidad Media

| Alerta | Condición | Impacto |
|--------|-----------|---------|
| **HighCPUUsage** | CPU > 80% por 5 min | Performance degradada |
| **HighMemoryUsage** | RAM > 80% por 5 min | Riesgo de OOM |
| **HighDiskUsage** | Disco < 20% libre | Planificar expansión |
| **ContainerRestarting** | Contenedor reinició | Posible inestabilidad |
| **DataHubGMSHighLatency** | p95 > 2s por 5 min | UX degradada |

### Ver Alertas Activas

- **Prometheus:** http://localhost:9090/alerts
- **Alertmanager:** http://localhost:9093

### Configurar Notificaciones

Editar `monitoring/alertmanager/alertmanager.yml`:

**Slack:**
```yaml
receivers:
  - name: 'slack-critical'
    slack_configs:
      - api_url: 'https://hooks.slack.com/services/T00/B00/XXX'
        channel: '#datahub-alerts'
        title: '🔥 {{ .GroupLabels.alertname }}'
        text: |
          *Severity:* {{ .GroupLabels.severity }}
          *Summary:* {{ .Annotations.summary }}
          *Description:* {{ .Annotations.description }}
```

**Email:**
```yaml
global:
  smtp_smarthost: 'smtp.gmail.com:587'
  smtp_from: 'alerts@example.com'
  smtp_auth_username: 'your-email@gmail.com'
  smtp_auth_password: 'your-app-password'

receivers:
  - name: 'email-oncall'
    email_configs:
      - to: 'oncall@example.com'
        subject: '[{{ .Status }}] DataHub Alert: {{ .GroupLabels.alertname }}'
```

Reiniciar después de editar:
```bash
docker compose restart alertmanager
```

---

## 📊 Dashboards de Grafana

### Dashboard Incluido: DataHub Overview

Paneles incluidos:
- ✅ Estado de Frontend y GMS
- 📊 CPU usage por contenedor (5min avg)
- 💾 Memory usage por contenedor
- 🌐 Network I/O (TX/RX)
- 💿 Disk usage del host

### Dashboards Recomendados para Importar

**Docker:**
- [Docker and System Monitoring](https://grafana.com/grafana/dashboards/179) (ID: 179)
- [Docker Container & Host Metrics](https://grafana.com/grafana/dashboards/10619) (ID: 10619)

**Node Exporter:**
- [Node Exporter Full](https://grafana.com/grafana/dashboards/1860) (ID: 1860)
- [Node Exporter for Prometheus](https://grafana.com/grafana/dashboards/11074) (ID: 11074)

**Loki:**
- [Loki Dashboard](https://grafana.com/grafana/dashboards/12611) (ID: 12611)

**Importar desde UI:**
1. Grafana → Dashboards → Import
2. Ingresar ID del dashboard
3. Seleccionar datasource: Prometheus
4. Importar

---

## 🛠️ Troubleshooting

### Problema: Prometheus no scrape métricas de DataHub GMS

**Síntoma:** Target `datahub-gms` en estado DOWN en http://localhost:9090/targets

**Diagnóstico:**
```bash
# 1. Verificar que GMS está corriendo
docker ps | grep datahub-gms

# 2. Verificar que expone métricas
curl http://localhost:8080/actuator/prometheus | head -20

# 3. Verificar red Docker
docker network inspect datahub_datahub_network | grep -A5 datahub-gms
docker network inspect monitoring_monitoring | grep -A5 prometheus
```

**Solución:**

Si GMS no expone `/actuator/prometheus`, editar `docker-compose.yml` de DataHub:

```yaml
datahub-gms:
  environment:
    - MANAGEMENT_ENDPOINTS_WEB_EXPOSURE_INCLUDE=prometheus,health,info
    - MANAGEMENT_METRICS_EXPORT_PROMETHEUS_ENABLED=true
```

Reiniciar:
```bash
docker compose restart datahub-gms
```

### Problema: Loki no recibe logs

**Síntoma:** Logs vacíos en Grafana → Explore → Loki

**Diagnóstico:**
```bash
# Verificar Promtail
docker compose ps promtail
docker compose logs promtail | tail -50

# Verificar acceso al socket Docker
docker exec monitoring-promtail ls -la /var/run/docker.sock
```

**Solución:**

Si Promtail no puede leer `/var/run/docker.sock`:

```bash
# Agregar permisos (Linux)
sudo chmod 666 /var/run/docker.sock

# O correr Promtail como root (no recomendado)
docker compose run --user root promtail
```

### Problema: Alertas no se envían

**Síntoma:** Alertas activas en Prometheus pero no llegan notificaciones

**Diagnóstico:**
```bash
# Verificar que Alertmanager recibe alertas
curl http://localhost:9093/api/v2/alerts | jq

# Ver logs de Alertmanager
docker compose logs alertmanager | grep -i "notify\|dispatch"

# Verificar configuración
docker compose exec alertmanager amtool config show
```

**Solución:**

Validar configuración de Slack/Email en `alertmanager/alertmanager.yml` y reiniciar:

```bash
docker compose restart alertmanager
```

### Problema: Grafana no conecta a datasources

**Síntoma:** Error "Bad Gateway" al acceder a dashboards

**Diagnóstico:**
```bash
# Verificar que Prometheus y Loki están up
docker compose ps prometheus loki

# Verificar logs de Grafana
docker compose logs grafana | grep -i "datasource\|error"
```

**Solución:**

Los datasources deben usar nombres DNS internos:
- `http://prometheus:9090` (NO `localhost`)
- `http://loki:3100` (NO `localhost`)

Verificar `grafana/provisioning/datasources/datasources.yml`.

---

## 🎯 SLIs y SLOs

### Service Level Indicators (SLIs)

Métricas que usamos para medir la salud del sistema:

| SLI | Métrica | Target |
|-----|---------|--------|
| **Disponibilidad** | `up{job="datahub-gms"}` | > 99.5% |
| **Latencia (p95)** | `http_server_requests_seconds` | < 1s |
| **Error rate** | `status=~"5.."` | < 1% |
| **Uptime** | Sin restarts inesperados | > 99% |

### Service Level Objectives (SLOs)

Objetivos medibles:

```yaml
SLO: Disponibilidad > 99.5% mensual
  - Downtime permitido: ~3.6 horas/mes
  - Alerta si disponibilidad < 99.5% en ventana de 7 días

SLO: Latencia p95 < 1s
  - Alerta si p95 > 1s por 5 minutos

SLO: Error rate < 1%
  - Alerta si error rate > 1% por 5 minutos
```

### Recording Rules para SLIs

Agregar a `prometheus/alerts.yml`:

```yaml
groups:
  - name: sli_recording
    interval: 30s
    rules:
      - record: datahub:availability:ratio
        expr: avg(up{job=~"datahub-.*"})

      - record: datahub:request_latency:p95
        expr: histogram_quantile(0.95, rate(http_server_requests_seconds_bucket{job="datahub-gms"}[5m]))

      - record: datahub:error_rate:ratio
        expr: |
          rate(http_server_requests_seconds_count{job="datahub-gms",status=~"5.."}[5m]) /
          rate(http_server_requests_seconds_count{job="datahub-gms"}[5m])
```

---

## 🔬 Debugging Workflows

### Workflow 1: Usuario reporta "DataHub está lento"

1. **Verificar disponibilidad:**
   ```promql
   up{job=~"datahub-.*"}
   ```

2. **Ver latencia actual:**
   ```promql
   histogram_quantile(0.95, rate(http_server_requests_seconds_bucket{job="datahub-gms"}[5m]))
   ```

3. **Revisar CPU/RAM:**
   ```promql
   rate(container_cpu_usage_seconds_total{name=~"datahub-.*"}[5m])
   container_memory_usage_bytes{name=~"datahub-.*"}
   ```

4. **Buscar errores en logs:**
   ```logql
   {service="datahub-gms"} |= "ERROR" | json | level="ERROR"
   ```

5. **Verificar dependencias (MySQL, OpenSearch, Kafka):**
   ```bash
   docker ps | grep -E "mysql|opensearch|kafka"
   docker stats --no-stream datahub-mysql-1 datahub-opensearch-1 datahub-kafka-broker-1
   ```

### Workflow 2: Alerta "HighMemoryUsage"

1. **Identificar contenedor:**
   Dashboard → Memory Usage → Ver cuál está > 80%

2. **Ver histórico de memoria:**
   ```promql
   container_memory_usage_bytes{name="datahub-gms-1"}[1h]
   ```

3. **Verificar si está creciendo (memory leak):**
   ```promql
   deriv(container_memory_usage_bytes{name="datahub-gms-1"}[10m])
   ```

4. **Ver logs de OOM o GC:**
   ```logql
   {service="datahub-gms"} |~ "OutOfMemory|GC|heap"
   ```

5. **Acciones:**
   - Si leak confirmado: Reiniciar servicio
   - Si crecimiento normal: Aumentar memoria limit

### Workflow 3: Alerta "DataHubGMSHighErrorRate"

1. **Ver distribución de errores por endpoint:**
   ```promql
   topk(10, rate(http_server_requests_seconds_count{job="datahub-gms",status=~"5.."}[5m]))
   ```

2. **Ver logs de errores:**
   ```logql
   {service="datahub-gms"} |= "ERROR" | json | status>=500
   ```

3. **Verificar dependencias:**
   - MySQL disponible?
   - OpenSearch disponible?
   - Kafka disponible?

4. **Ver si hay timeout:**
   ```logql
   {service="datahub-gms"} |~ "timeout|connection refused"
   ```

---

## 📚 Mejoras Futuras

### Fase 1 (Implementado) ✅
- [x] Prometheus para métricas
- [x] Grafana para dashboards
- [x] Loki para logs
- [x] Alertmanager para alertas
- [x] cAdvisor para métricas Docker
- [x] Node Exporter para métricas del host

### Fase 2 (Pendiente)
- [ ] **MySQL Exporter** — Métricas de base de datos (queries, locks, replication lag)
- [ ] **Kafka Exporter** — Métricas de Kafka (lag, throughput, partition health)
- [ ] **OpenSearch Exporter** — Métricas de búsqueda (indexing rate, query latency)

### Fase 3 (Avanzado)
- [ ] **Distributed Tracing** — Jaeger o Tempo para trace requests end-to-end
- [ ] **Service Mesh** — Istio/Linkerd para observabilidad automática
- [ ] **APM** — Application Performance Monitoring (Elastic APM, Datadog)
- [ ] **Synthetic Monitoring** — Blackbox exporter para health checks externos
- [ ] **Log Sampling** — Para reducir volumen en producción

---

## 📖 Referencias

- [Prometheus Best Practices](https://prometheus.io/docs/practices/)
- [Grafana Documentation](https://grafana.com/docs/grafana/latest/)
- [Loki LogQL](https://grafana.com/docs/loki/latest/logql/)
- [Spring Boot Actuator Metrics](https://docs.spring.io/spring-boot/docs/current/reference/html/actuator.html#actuator.metrics)
- [cAdvisor on GitHub](https://github.com/google/cadvisor)
- [SRE Book - Monitoring Distributed Systems](https://sre.google/sre-book/monitoring-distributed-systems/)
