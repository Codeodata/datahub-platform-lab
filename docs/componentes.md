# Componentes de DataHub — Referencia Técnica

Este documento mapea cada contenedor del stack DataHub con su imagen, puertos, volúmenes, variables de entorno críticas y healthcheck.

Obtener lista actual de contenedores:
```bash
docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}"
```

---

## datahub-frontend

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `acryldata/datahub-frontend-react:<tag>` |
| Puerto      | `9002:9002` |
| Protocolo   | HTTP |
| Volúmenes   | ninguno (stateless) |
| Red         | `datahub_network` |

### Variables de entorno críticas

```env
DATAHUB_GMS_URL=http://datahub-gms:8080
DATAHUB_SECRET=YouKnowNothing
JAVA_OPTS=-Xms512m -Xmx512m
```

### Healthcheck

```bash
curl -f http://localhost:9002/
# O desde dentro del contenedor:
docker exec datahub-frontend-quickstart-1 curl -f http://localhost:9002/
```

### Logs

```bash
docker logs datahub-frontend-quickstart-1 --tail=100 -f
```

---

## datahub-gms

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `acryldata/datahub-gms:<tag>` |
| Puerto      | `8080:8080` |
| Protocolo   | HTTP (REST + GraphQL) |
| Volúmenes   | ninguno (stateless — datos en MySQL/ES) |
| Red         | `datahub_network` |

### Variables de entorno críticas

```env
EBEAN_DATASOURCE_HOST=mysql
EBEAN_DATASOURCE_PORT=3306
EBEAN_DATASOURCE_USERNAME=datahub
EBEAN_DATASOURCE_PASSWORD=datahub
ELASTICSEARCH_HOST=elasticsearch
ELASTICSEARCH_PORT=9200
KAFKA_BOOTSTRAP_SERVER=broker:29092
SCHEMA_REGISTRY_URL=http://schema-registry:8081
JAVA_OPTS=-Xms1g -Xmx1g
```

### Healthcheck

```bash
curl http://localhost:8080/health
# Esperado: {"status":"UP"}
```

### Logs importantes

```bash
docker logs datahub-datahub-gms-quickstart-1 2>&1 | grep -E "ERROR|WARN|Started"
```

---

## mysql

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `mysql:8.2` (o `8.0`) |
| Puerto      | `3306:3306` |
| Protocolo   | MySQL/TCP |
| Volúmenes   | `mysqldata:/var/lib/mysql` |
| Net         | `datahub_network` |

### Variables de entorno críticas

```env
MYSQL_DATABASE=datahub
MYSQL_USER=datahub
MYSQL_PASSWORD=datahub
MYSQL_ROOT_PASSWORD=datahub
```

### Healthcheck

```bash
docker exec datahub-mysql-1 mysqladmin ping -h localhost -u datahub -pdatahub
# Esperado: mysqld is alive
```

### Explorar base de datos

```bash
docker exec -it datahub-mysql-1 mysql -u datahub -pdatahub datahub
```

```sql
SHOW TABLES;
SELECT count(*) FROM metadata_aspect_v2;
```

---

## elasticsearch / opensearch

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `opensearchproject/opensearch:2.x` o `elasticsearch:7.10.x` |
| Puertos     | `9200:9200` (HTTP), `9300:9300` (TCP interno) |
| Volúmenes   | `esdata:/usr/share/opensearch/data` |
| Net         | `datahub_network` |

### Variables de entorno críticas

```env
discovery.type=single-node
ES_JAVA_OPTS=-Xms1g -Xmx1g
OPENSEARCH_JAVA_OPTS=-Xms1g -Xmx1g
```

### Healthcheck

```bash
curl http://localhost:9200/_cluster/health?pretty
# Esperado: "status" : "green" o "yellow"

# Ver índices de DataHub
curl http://localhost:9200/_cat/indices?v
```

---

## kafka-broker (cp-kafka)

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `confluentinc/cp-kafka:7.x` |
| Puertos     | `9092:9092` (externo), `29092` (interno) |
| Volúmenes   | `broker:/var/lib/kafka/data` |
| Net         | `datahub_network` |

### Variables de entorno críticas

```env
KAFKA_BROKER_ID=1
KAFKA_ZOOKEEPER_CONNECT=zookeeper:2181
KAFKA_ADVERTISED_LISTENERS=PLAINTEXT://broker:29092,PLAINTEXT_HOST://localhost:9092
KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR=1
```

### Healthcheck

```bash
docker exec datahub-kafka-broker-1 kafka-broker-api-versions \
  --bootstrap-server localhost:9092

# Ver topics de DataHub
docker exec datahub-kafka-broker-1 kafka-topics \
  --list --bootstrap-server localhost:9092
```

### Topics principales de DataHub

| Topic                          | Descripción                           |
|-------------------------------|---------------------------------------|
| `MetadataChangeEvent_v4`      | Eventos de cambio de metadatos        |
| `MetadataAuditEvent_v4`       | Auditoría de cambios                  |
| `MetadataChangeProposal_v1`   | Propuestas de cambio                  |
| `MetadataChangeLog_Versioned_v1` | Log versionado de cambios          |
| `FailedMetadataChangeProposal_v1` | Cambios fallidos (DLQ)             |

---

## zookeeper

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `confluentinc/cp-zookeeper:7.x` |
| Puerto      | `2181:2181` |
| Volúmenes   | ninguno en quickstart |
| Net         | `datahub_network` |

### Healthcheck

```bash
echo ruok | nc localhost 2181
# Esperado: imok
```

---

## schema-registry

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `confluentinc/cp-schema-registry:7.x` |
| Puerto      | `8081:8081` |
| Net         | `datahub_network` |

### Healthcheck

```bash
curl http://localhost:8081/subjects
# Esperado: array JSON con subjects registrados
```

---

## datahub-mae-consumer

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `acryldata/datahub-mae-consumer:<tag>` |
| Puerto      | ninguno expuesto |
| Net         | `datahub_network` |

Consume el topic `MetadataAuditEvent_v4` y actualiza Elasticsearch y el grafo de relaciones.

### Logs

```bash
docker logs datahub-mae-consumer --tail=200 -f
```

---

## datahub-mce-consumer

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `acryldata/datahub-mce-consumer:<tag>` |
| Puerto      | ninguno expuesto |
| Net         | `datahub_network` |

Consume el topic `MetadataChangeEvent_v4` y persiste en MySQL vía GMS.

### Logs

```bash
docker logs datahub-mce-consumer --tail=200 -f
```

---

## datahub-actions

| Atributo    | Valor |
|-------------|-------|
| Imagen      | `acryldata/datahub-actions:<tag>` |
| Puerto      | ninguno expuesto |
| Net         | `datahub_network` |

Framework de automatización de eventos. Permite reaccionar a cambios en metadatos con acciones personalizadas (Slack, Jira, webhooks).

### Logs

```bash
docker logs datahub-datahub-actions-quickstart-1 --tail=100 -f
```

---

## datahub-upgrade (system-update)

Es un **job** (no un servicio persistente). Se ejecuta al arrancar, aplica migraciones de base de datos y actualiza índices de Elasticsearch. Una vez completado, el contenedor sale con código 0.

```bash
# Verificar que completó exitosamente
docker ps -a --filter "name=system-update" --format "{{.Names}}\t{{.Status}}"
# Esperado: Exited (0)
```

---

## Resumen de recursos (docker stats)

```bash
docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}"
```

Valores típicos en reposo:

| Contenedor        | CPU  | RAM     |
|-------------------|------|---------|
| datahub-gms       | 0.5% | 700 MB  |
| elasticsearch     | 0.1% | 1.2 GB  |
| mysql             | 0.1% | 400 MB  |
| kafka             | 0.2% | 500 MB  |
| frontend          | 0.0% | 200 MB  |
| mae-consumer      | 0.1% | 300 MB  |
| mce-consumer      | 0.1% | 300 MB  |
| actions           | 0.0% | 150 MB  |
