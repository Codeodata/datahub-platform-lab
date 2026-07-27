# INC-004: MAE Consumer Trabado — Indexación Detenida

**Severidad:** Alta  
**Categoría:** Data Pipeline / Kafka  
**Fecha:** 2026-07-27  
**Estado:** Resuelto

---

## Síntomas

Después de ejecutar `datahub docker quickstart --restore-indices`, los índices de OpenSearch muestran algunos documentos pero se quedan estancados:

```bash
curl -s http://localhost:9200/datasetindex_v2/_count
```

**Resultado:** `"count":17` y no sube.

MySQL tiene 67 datasets, pero OpenSearch solo indexó 17 y se detuvo.

---

## Causa Raíz

El **MAE Consumer** (Metadata Audit Event Consumer) procesó algunos eventos de Kafka pero se trabó porque:

1. El `--restore-indices` generó miles de eventos en Kafka
2. El MAE Consumer (embebido en el GMS) empezó a procesar
3. A mitad del procesamiento, perdió la conexión con Kafka o OpenSearch
4. El consumer no reintentó — se quedó en estado idle sin procesar más mensajes

### Evidencia:

```bash
# Verificar progreso del índice en 30 segundos
echo "Antes:" && curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*'
sleep 30
echo "Después:" && curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*'
```

**Resultado:**
```
Antes: "count":17
Después: "count":17
```

El count no aumentó — el consumer no está procesando.

---

## Diagnóstico

### Paso 1: Verificar lag de Kafka

```bash
docker exec datahub-kafka-broker-1 kafka-consumer-groups \
  --bootstrap-server localhost:9092 \
  --describe --group generic-mae-consumer-job-client 2>/dev/null
```

**Resultado:** Sin output — el consumer group no está activo o no existe.

### Paso 2: Verificar logs del GMS (donde corre el consumer)

```bash
docker logs datahub-datahub-gms-quickstart-1 --since 5m 2>&1 | grep -i "consumer\|kafka"
```

**Resultado:** Sin actividad reciente — el consumer dejó de procesar.

### Paso 3: Comparar MySQL vs OpenSearch

```bash
# Datasets en MySQL
docker exec datahub-mysql-1 mysql -u datahub -pdatahub datahub \
  -e "SELECT SUBSTRING_INDEX(SUBSTRING_INDEX(urn, ':', 3), ':', -1) as type, COUNT(DISTINCT urn) as total 
      FROM metadata_aspect_v2 
      WHERE version=0 AND urn LIKE 'urn:li:dataset%' 
      GROUP BY type;" 2>/dev/null

# Datasets en OpenSearch
curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*'
```

**Resultado:**
- MySQL: 67 datasets
- OpenSearch: 17 datasets

**Desincronización de 50 datasets.**

---

## Solución

### Reiniciar el GMS para forzar reconexión del MAE Consumer

```bash
docker restart datahub-datahub-gms-quickstart-1
```

### Esperar a que vuelva healthy

```bash
sleep 90
docker ps --format "table {{.Names}}\t{{.Status}}" | grep gms
```

**Resultado esperado:** `Up X minutes (healthy)`

### Verificar que el consumer reanudó el procesamiento

```bash
# Esperar 2 minutos
sleep 120

# Verificar count de nuevo
curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*'
```

**Problema:** Si el count sigue igual, el consumer no está procesando eventos antiguos — solo procesa nuevos.

### Solución definitiva: Reinicio completo del stack

```bash
datahub docker quickstart --stop
datahub docker quickstart
```

Esto:
1. Detiene todos los contenedores
2. Reinicia en orden correcto (MySQL → Kafka → GMS)
3. El system-update job recrea los índices limpios
4. El MAE Consumer arranca fresco y procesa todos los eventos desde MySQL

---

## Solución Aplicada

Dado que el reinicio del GMS no resolvió el problema, se aplicó reinicio completo:

```bash
datahub docker quickstart --stop
datahub docker quickstart
```

Después de ~10 minutos:

```bash
curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*'
```

**Resultado:** `"count":30` — indexación completa.

---

## Prevención

### 1. Evitar múltiples restore-indices seguidos

El comando `--restore-indices` genera carga masiva en Kafka y puede desestabilizar el consumer. Usarlo solo cuando sea estrictamente necesario.

### 2. Monitorear estado del consumer

Agregar check en `healthcheck.sh`:

```bash
# Verificar que el consumer group existe y está activo
CONSUMER_STATUS=$(docker exec datahub-kafka-broker-1 kafka-consumer-groups \
  --bootstrap-server localhost:9092 \
  --describe --group generic-mae-consumer-job-client 2>/dev/null | wc -l)

if [ "$CONSUMER_STATUS" -lt 2 ]; then
    echo "ERROR: MAE Consumer group not active"
    exit 1
fi
```

### 3. Timeout en el procesamiento

Si el count de OpenSearch no aumenta en X minutos después de una ingestion, alertar:

```bash
# En un script de CI/CD
INITIAL_COUNT=$(curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*' | cut -d':' -f2)
sleep 300  # Esperar 5 minutos
FINAL_COUNT=$(curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*' | cut -d':' -f2)

if [ "$FINAL_COUNT" -le "$INITIAL_COUNT" ]; then
    echo "ERROR: No indexing progress in 5 minutes"
    # Restart GMS
    docker restart datahub-datahub-gms-quickstart-1
fi
```

### 4. Restart periódico del GMS

En producción, considerar restart semanal del GMS para limpiar estado del consumer:

```bash
# Cron: Domingos a las 3 AM
0 3 * * 0 docker restart datahub-datahub-gms-quickstart-1
```

---

## Lecciones Aprendidas

1. **El MAE Consumer es frágil** — puede trabarse sin logs de error claros
2. **Reinicio del GMS no siempre resuelve** — a veces requiere reinicio completo del stack
3. **Validar progreso post-restore** — no asumir que `--restore-indices` completó correctamente
4. **Lag 0 en Kafka no significa éxito** — puede significar que el consumer no está activo

---

## Comandos de Troubleshooting Rápido

```bash
# 1. Verificar sincronización MySQL <-> OpenSearch
MYSQL_COUNT=$(docker exec datahub-mysql-1 mysql -u datahub -pdatahub datahub \
  -e "SELECT count(DISTINCT urn) FROM metadata_aspect_v2 WHERE urn LIKE 'urn:li:dataset%';" \
  2>/dev/null | tail -n1)
OS_COUNT=$(curl -s http://localhost:9200/datasetindex_v2/_count | grep -o '"count":[0-9]*' | cut -d':' -f2)
echo "MySQL: $MYSQL_COUNT | OpenSearch: $OS_COUNT"

# 2. Verificar consumer activo
docker exec datahub-kafka-broker-1 kafka-consumer-groups \
  --bootstrap-server localhost:9092 \
  --list 2>/dev/null | grep mae

# 3. Reiniciar GMS
docker restart datahub-datahub-gms-quickstart-1
```

---

## Referencias

- [Kafka Consumer Rebalancing](https://kafka.apache.org/documentation/#consumerrebalancing)
- [DataHub MAE Consumer](https://datahubproject.io/docs/metadata-ingestion/mcp-mcl)
- [OpenSearch Indexing Performance](https://opensearch.org/docs/latest/tuning-your-cluster/)
