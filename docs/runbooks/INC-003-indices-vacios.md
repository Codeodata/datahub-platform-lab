# INC-003: Índices de OpenSearch Vacíos Tras Ingestion

**Severidad:** Alta  
**Categoría:** Data Pipeline / Indexing  
**Fecha:** 2026-07-27  
**Estado:** Resuelto

---

## Síntomas

Después de ejecutar:

```bash
datahub datapack load showcase-ecommerce
```

La ingestion reporta éxito:
```
Pipeline finished successfully; produced 54 events
Data pack 'showcase-ecommerce' loaded successfully.
```

Pero la UI de DataHub no muestra datasets. Al verificar OpenSearch:

```bash
curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*'
```

**Resultado:** `"count":0` — el índice está vacío.

---

## Causa Raíz

Los metadatos se escribieron correctamente en **MySQL** (source of truth), pero no se indexaron en **OpenSearch** porque:

1. El **MAE Consumer** (Metadata Audit Event Consumer) no estaba procesando eventos de Kafka
2. Los eventos quedaron en Kafka sin consumir
3. El MAE Consumer estaba embebido en el GMS y perdió conexión con Kafka durante el `restore-indices`

### Flujo esperado:

```
datahub ingest
    ↓
  GMS API
    ↓
  MySQL (✓ datos escritos)
    ↓
  Kafka (✓ eventos publicados)
    ↓
  MAE Consumer (✗ no procesando)
    ↓
  OpenSearch (✗ índice vacío)
```

---

## Diagnóstico

### Paso 1: Verificar datos en MySQL

```bash
docker exec datahub-mysql-1 mysql -u datahub -pdatahub datahub \
  -e "SELECT count(*) FROM metadata_aspect_v2;"
```

**Resultado:** `4340` registros — los datos SÍ llegaron a MySQL.

### Paso 2: Verificar índices en OpenSearch

```bash
curl -s http://localhost:9200/_cat/indices?v | grep datasetindex
```

**Resultado:**
```
yellow open datasetindex_v2_1785155263319  eDXDmvMiSUSNmwTNz3PHaQ  1  1  0  0  208b  208b
```

El índice existe pero tiene **0 documentos** (208b es solo metadata del índice vacío).

### Paso 3: Verificar lag de Kafka

```bash
docker exec datahub-kafka-broker-1 kafka-consumer-groups \
  --bootstrap-server localhost:9092 \
  --describe --group generic-mae-consumer-job-client 2>/dev/null | \
  awk '{sum += $5} END {print "LAG total:", sum}'
```

**Resultado:** `LAG total: 0` — Kafka no tiene eventos pendientes, el consumer procesó todo pero no indexó.

### Paso 4: Verificar logs del GMS (donde corre el MAE Consumer)

```bash
docker logs datahub-datahub-gms-quickstart-1 --tail=200 2>&1 | \
  grep -i "index\|opensearch\|error"
```

**Resultado:**
```
ERROR [type=index_not_found_exception, reason=no such index [containerindex_v2]]
ERROR c.l.m.s.e.query.ESSearchDAO:501 - Aggregation query failed
ERROR [Consumer clientId=consumer-generic-mae-consumer-job-client-5]
  Asynchronous auto-commit of offsets failed: consumer kicked out of group
```

El MAE Consumer perdió su membership del grupo de Kafka y no reconectó.

---

## Solución

### Opción A: Reiniciar el GMS (rápido)

```bash
docker restart datahub-datahub-gms-quickstart-1
```

Esperar 60-90 segundos a que vuelva healthy:

```bash
docker ps --format "table {{.Names}}\t{{.Status}}" | grep gms
```

El MAE Consumer reconecta automáticamente pero **solo procesa eventos nuevos**, no los antiguos.

### Opción B: Forzar re-indexación desde MySQL (completo)

```bash
datahub docker quickstart --restore-indices
```

Esto lee todos los datos de MySQL y los re-indexa en OpenSearch. Tarda 3-5 minutos.

**Importante:** Si después del `--restore-indices` los índices siguen vacíos, el problema es que el job creó índices nuevos pero el GMS no procesó los eventos. Reiniciar el GMS resuelve el problema.

---

## Solución Aplicada

1. Reiniciar todo el stack limpio:

```bash
datahub docker quickstart --stop
datahub docker quickstart
```

2. Esperar a que arranque completamente (~5 minutos)

3. Recargar datos:

```bash
datahub datapack load showcase-ecommerce
```

4. Verificar indexación:

```bash
curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*'
```

**Resultado:** `"count":30` — datos indexados correctamente.

---

## Prevención

### 1. Health Check del MAE Consumer

Agregar verificación específica del consumer en `healthcheck.sh`:

```bash
# Verificar lag de Kafka
LAG=$(docker exec datahub-kafka-broker-1 kafka-consumer-groups \
  --bootstrap-server localhost:9092 \
  --describe --group generic-mae-consumer-job-client 2>/dev/null | \
  awk 'NR>1 {sum += $5} END {print sum}')

if [ "$LAG" -gt 100 ]; then
    echo "WARNING: MAE Consumer lag is $LAG"
fi
```

### 2. Validar indexación post-ingestion

Después de cada `datahub ingest`, verificar que los datos llegaron a OpenSearch:

```bash
datahub ingest -c source.yml
sleep 60  # Esperar indexación
DATASET_COUNT=$(curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*' | cut -d':' -f2)
echo "Datasets indexed: $DATASET_COUNT"
```

### 3. Alertas de desincronización

Comparar counts de MySQL vs OpenSearch periódicamente:

```bash
MYSQL_COUNT=$(docker exec datahub-mysql-1 mysql -u datahub -pdatahub datahub \
  -e "SELECT count(DISTINCT urn) FROM metadata_aspect_v2 WHERE urn LIKE 'urn:li:dataset%';" \
  2>/dev/null | tail -n1)

OS_COUNT=$(curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*' | cut -d':' -f2)

if [ "$MYSQL_COUNT" -ne "$OS_COUNT" ]; then
    echo "ALERT: MySQL has $MYSQL_COUNT datasets but OpenSearch has $OS_COUNT"
fi
```

---

## Lecciones Aprendidas

1. **MySQL es la fuente de verdad** — OpenSearch es solo un índice que se puede reconstruir
2. **El MAE Consumer es crítico** — si no procesa, la UI queda vacía aunque los datos existan
3. **Reinicio del stack > restore-indices** — el restore-indices puede dejar el sistema en estado inconsistente
4. **Validar ambos lados** — verificar MySQL Y OpenSearch después de cada ingestion

---

## Referencias

- [DataHub Architecture](https://datahubproject.io/docs/architecture/architecture)
- [Kafka Consumer Groups](https://kafka.apache.org/documentation/#consumerconfigs)
- [OpenSearch Index Management](https://opensearch.org/docs/latest/im-plugin/index/)
- [DataHub Troubleshooting Indexing](https://datahubproject.io/docs/troubleshooting/quickstart)
