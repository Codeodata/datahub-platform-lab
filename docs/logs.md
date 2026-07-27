# Logs de DataHub — Guía de Análisis

## Comandos base

```bash
# Ver logs en tiempo real de un servicio
docker logs <contenedor> -f

# Últimas N líneas
docker logs <contenedor> --tail=200

# Con timestamps
docker logs <contenedor> --timestamps

# Filtrar errores
docker logs <contenedor> 2>&1 | grep -i "error\|exception\|fatal"

# Ver todos los servicios a la vez (requiere compose file)
docker compose -f ~/.datahub/quickstart/docker-compose.quickstart-profile.yml logs -f
```

---

## datahub-gms

```bash
docker logs datahub-datahub-gms-quickstart-1 --tail=500 -f
```

### Logs normales al arrancar

```
INFO  c.l.g.a.Application - Starting DataHub GMS...
INFO  c.l.g.a.Application - Connecting to MySQL at mysql:3306
INFO  c.l.g.a.Application - MySQL connection established
INFO  c.l.g.a.Application - Connecting to Elasticsearch at elasticsearch:9200
INFO  c.l.g.a.Application - Elasticsearch cluster health: GREEN
INFO  c.l.g.a.Application - DataHub GMS started successfully on port 8080
```

### Logs normales en operación

```
INFO  c.l.g.s.EntityService - Ingesting entity urn:li:dataset:(...)
INFO  c.l.g.s.SearchService - Search query: "orders" returned 15 results
INFO  c.l.g.s.LineageService - Lineage update for urn:li:dataset:(...)
```

### Warnings (no críticos)

```
WARN  c.l.g.s.EntityService - Entity not found: urn:li:dataset:(...)
WARN  c.l.g.s.SearchService - Slow query (>2s): query="*" filters={...}
WARN  c.l.g.s.KafkaEventProducer - Kafka producer lag detected
```

### Errores (requieren atención)

```
ERROR c.l.g.s.EntityService - Failed to write aspect: ConnectionException
ERROR c.l.g.d.MySQLAspectDao  - SQL Exception: Deadlock found
ERROR c.l.g.s.ESSearchDAO     - Elasticsearch timeout after 30000ms
ERROR c.l.g.s.KafkaProducer   - Failed to produce message to topic MetadataChangeEvent_v4
```

---

## MySQL

```bash
docker logs datahub-mysql-1 --tail=200
```

### Logs normales

```
[System] [MY-010931] /usr/sbin/mysqld: ready for connections.
[System] [MY-011323] X Plugin ready for connections. Bind-address: '::' port: 33060, socket: /var/run/mysqld/mysqlx.sock
```

### Warnings

```
[Warning] [MY-010055] IP address '172.18.0.5' could not be resolved: ...
[Warning] [MY-013360] Plugin sha256_password reported: ...
```

### Errores

```
[ERROR] [MY-010020] Data Dictionary initialization failed.
[ERROR] [MY-010119] Aborting
```

---

## Elasticsearch / OpenSearch

```bash
docker logs datahub-opensearch-1 --tail=200
```

### Logs normales

```
[INFO ][o.o.n.Node           ] [opensearch] version[2.x.x]
[INFO ][o.o.e.NodeEnvironment] using [1] data paths, mounts [[/usr/share/opensearch/data]]
[INFO ][o.o.n.Node           ] [opensearch] started
[INFO ][o.o.c.r.ClusterBootstrapService] [opensearch] master node changed {previous [], current [{opensearch}{...}]}
```

### Warnings

```
[WARN ][o.o.i.e.Engine       ] [opensearch] failed engine [index]
[WARN ][o.o.c.r.a.AllocationService] [opensearch] high disk watermark [90%] exceeded
```

### Errores

```
[ERROR][o.o.b.Bootstrap      ] [opensearch] node validation exception
[ERROR][o.o.t.TcpTransport   ] [opensearch] exception caught on transport layer
```

### Revisar salud del cluster

```bash
curl http://localhost:9200/_cluster/health?pretty
curl http://localhost:9200/_cat/shards?v
curl http://localhost:9200/_cat/nodes?v
```

---

## Kafka (broker)

```bash
docker logs datahub-kafka-broker-1 --tail=200
```

### Logs normales

```
INFO [KafkaServer id=1] started (kafka.server.KafkaServer)
INFO [LogDirFailureChannel] Allocating memory for 0 future segments (kafka.server.LogDirFailureChannel)
INFO [ReplicaManager broker=1] Partition [MetadataChangeEvent_v4,0] starts at leader epoch 0 (kafka.server.ReplicaManager)
```

### Warnings

```
WARN [ReplicaFetcherManager] Error in fetch request. (kafka.server.ReplicaFetcherManager)
WARN [GroupCoordinator 1] Offset commit failed on partition ... (kafka.coordinator.group.GroupCoordinator)
```

### Errores

```
ERROR [KafkaServer id=1] Fatal error during KafkaServer startup. Prepare to shutdown (kafka.server.KafkaServer)
ERROR [KafkaServer id=1] Unable to connect to ZooKeeper at zookeeper:2181
```

### Ver lag de consumers

```bash
docker exec datahub-kafka-broker-1 kafka-consumer-groups \
  --bootstrap-server localhost:9092 \
  --describe --all-groups
```

---

## datahub-frontend

```bash
docker logs datahub-frontend-quickstart-1 --tail=200
```

### Logs normales

```
[info] play.api.Play - Application started (Prod) (no global state)
[info] p.c.s.AkkaHttpServer - Listening for HTTP on /0.0.0.0:9002
```

### Errores

```
[error] c.l.d.f.p.GmsClientFactory - Failed to connect to GMS at http://datahub-gms:8080
[error] play.api.http.HttpErrorHandler - 503 Service Unavailable
```

---

## MAE Consumer / MCE Consumer

```bash
docker logs datahub-mae-consumer --tail=200 -f
docker logs datahub-mce-consumer --tail=200 -f
```

### Logs normales

```
INFO  c.l.m.c.MaeConsumer - Starting MAE consumer, subscribing to MetadataAuditEvent_v4
INFO  c.l.m.c.MaeConsumer - Processing event for entity urn:li:dataset:(...)
INFO  c.l.m.c.MaeConsumer - Successfully updated Elasticsearch index
```

### Errores

```
ERROR c.l.m.c.MaeConsumer - Failed to process MAE event. Retrying...
ERROR c.l.m.c.MaeConsumer - Max retries exceeded. Message sent to DLQ.
```

---

## datahub-actions

```bash
docker logs datahub-datahub-actions-quickstart-1 --tail=100 -f
```

### Logs normales

```
[INFO]  [action_manager] Starting DataHub Actions framework
[INFO]  [pipeline_manager] Pipeline 'ingestion_executor' started
```

---

## Script para ver todos los logs de error

```bash
#!/bin/bash
# Ver errores de todos los contenedores en una sola vista
for container in $(docker ps --format "{{.Names}}" | grep datahub); do
  echo "=== $container ==="
  docker logs "$container" 2>&1 | grep -i "error\|exception\|fatal" | tail -5
  echo ""
done
```

---

## Patrones de log para monitoreo

| Patrón              | Severidad | Acción |
|---------------------|-----------|--------|
| `started successfully` | Info | Normal |
| `WARN`              | Warning   | Registrar, monitorear |
| `ERROR`             | Error     | Investigar, alertar |
| `FATAL`             | Crítico   | Acción inmediata |
| `ConnectionException` | Error   | Verificar red/servicio dependiente |
| `Timeout`           | Error     | Verificar recursos (CPU, RAM, disco) |
| `Deadlock`          | Error     | Revisar carga en MySQL |
| `OOM\|OutOfMemory`  | Crítico   | Aumentar heap / RAM |
| `DLQ\|Dead Letter`  | Warning   | Mensajes perdidos en Kafka |
