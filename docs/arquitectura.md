# Arquitectura de DataHub

## ¿Qué es DataHub?

DataHub es una plataforma de metadatos de tercera generación, open-source, creada originalmente por LinkedIn. Permite **descubrir, gobernar y observar** los datos de una organización: quién los produce, quién los consume, qué significan, y cómo se relacionan entre sí.

Es comparable a Collibra en sus capacidades de catálogo de datos y data governance, pero con foco en la integración con el Modern Data Stack (Snowflake, dbt, Airflow, Kafka, etc.).

---

## Flujo de datos (vista de alto nivel)

```
Usuario / Herramienta externa
         │
         ▼
┌─────────────────────┐
│  datahub-frontend   │  React UI  →  puerto 9002
└────────┬────────────┘
         │  GraphQL / REST
         ▼
┌─────────────────────┐
│   datahub-gms       │  Generalized Metadata Service  →  puerto 8080
│   (Spring Boot)     │  API Rest.li + GraphQL
└────────┬────────────┘
         │
    ┌────┴──────────────────────────────┐
    │                                   │
    ▼                                   ▼
┌──────────┐                   ┌──────────────────┐
│  MySQL   │  almacenamiento   │ Elasticsearch /  │  índice de búsqueda
│  :3306   │  primario         │ OpenSearch :9200  │  y grafo de relaciones
└──────────┘                   └──────────────────┘
         │
         ▼
┌─────────────────────┐
│   Apache Kafka      │  bus de eventos  →  broker :9092
│   + ZooKeeper :2181 │
└────────┬────────────┘
         │
    ┌────┴──────────────────┐
    │                       │
    ▼                       ▼
┌──────────────┐   ┌──────────────┐
│ MAE Consumer │   │ MCE Consumer │
│ (Metadata    │   │ (Metadata    │
│  Audit Event)│   │  Change Event│
└──────────────┘   └──────────────┘
         │
         ▼
┌─────────────────────┐
│  datahub-actions    │  automatizaciones y reacciones a eventos
└─────────────────────┘
```

---

## Componentes en detalle

### 1. datahub-frontend (React)
- **¿Qué hace?** Interfaz web para explorar datasets, linaje, glosario, tags y usuarios.
- **Puerto:** `9002`
- **Imagen:** `acryldata/datahub-frontend-react`
- **Healthcheck:** `curl -f http://localhost:9002/`
- **Depende de:** datahub-gms (healthcheck)

### 2. datahub-gms (Generalized Metadata Service)
- **¿Qué hace?** Núcleo del sistema. Expone APIs REST (Rest.li) y GraphQL para leer/escribir metadatos. Coordina MySQL, Elasticsearch y Kafka.
- **Puerto:** `8080`
- **Imagen:** `acryldata/datahub-gms`
- **Healthcheck:** `curl -f http://localhost:8080/health`
- **Depende de:** MySQL, Elasticsearch, Kafka (todos healthy)

### 3. MySQL
- **¿Qué hace?** Almacenamiento primario de todos los metadatos (entidades, aspectos, relaciones).
- **Puerto:** `3306`
- **Imagen:** `mysql:8.2`
- **Datos en:** volumen `mysqldata` → `/var/lib/mysql`
- **Healthcheck:** `mysqladmin ping -h localhost`

### 4. Elasticsearch / OpenSearch
- **¿Qué hace?** Índice de búsqueda full-text y grafo de relaciones (linaje). Permite búsquedas rápidas sobre los metadatos.
- **Puertos:** `9200` (HTTP), `9300` (TCP entre nodos)
- **Imagen:** `opensearchproject/opensearch` o `elasticsearch:7.x`
- **Datos en:** volumen `esdata` → `/usr/share/opensearch/data`
- **Healthcheck:** `curl -f http://localhost:9200/_cluster/health`

### 5. Apache Kafka (Broker)
- **¿Qué hace?** Bus de mensajes que desacopla productores y consumidores de eventos de metadatos. Transporta MCE (Metadata Change Events) y MAE (Metadata Audit Events).
- **Puerto:** `9092` (externo), `29092` (interno entre contenedores)
- **Imagen:** `confluentinc/cp-kafka`
- **Datos en:** volumen `broker` → `/var/lib/kafka/data`
- **Healthcheck:** `kafka-broker-api-versions --bootstrap-server localhost:9092`

### 6. ZooKeeper
- **¿Qué hace?** Coordinación de clúster para Kafka (elegir líder, mantener estado).
- **Puerto:** `2181`
- **Imagen:** `confluentinc/cp-zookeeper`
- **Healthcheck:** `echo ruok | nc localhost 2181`

### 7. Schema Registry
- **¿Qué hace?** Registra y valida los schemas Avro de los mensajes Kafka.
- **Puerto:** `8081`
- **Imagen:** `confluentinc/cp-schema-registry`

### 8. MAE Consumer
- **¿Qué hace?** Consume Metadata Audit Events de Kafka y actualiza el índice de Elasticsearch y el grafo.
- **Sin puerto expuesto** (proceso interno)
- **Imagen:** `acryldata/datahub-mae-consumer`

### 9. MCE Consumer
- **¿Qué hace?** Consume Metadata Change Events de Kafka y los persiste en MySQL vía GMS.
- **Sin puerto expuesto** (proceso interno)
- **Imagen:** `acryldata/datahub-mce-consumer`

### 10. datahub-actions
- **¿Qué hace?** Framework de automatización. Reacciona a eventos del sistema (ej: cuando se crea un tag, enviar notificación). Permite integraciones con Slack, Jira, etc.
- **Imagen:** `acryldata/datahub-actions`

### 11. datahub-upgrade / system-update
- **¿Qué hace?** Job de inicialización que aplica migraciones de base de datos y actualiza índices. Se ejecuta una sola vez al arrancar.
- **Es un job, no un servicio permanente.**

---

## Orden de arranque (dependencias)

```
ZooKeeper (healthy)
    │
    ▼
Kafka broker (healthy)
    │
    ├──▶ Schema Registry
    │
MySQL (healthy) + Elasticsearch (healthy)
    │
    ▼
datahub-upgrade / system-update (completado)
    │
    ▼
datahub-gms (healthy)
    │
    ├──▶ MAE Consumer
    ├──▶ MCE Consumer
    ├──▶ datahub-actions
    └──▶ datahub-frontend
```

---

## Puertos resumen

| Componente          | Puerto externo | Protocolo |
|---------------------|---------------|-----------|
| datahub-frontend    | 9002          | HTTP      |
| datahub-gms         | 8080          | HTTP      |
| MySQL               | 3306          | TCP       |
| Elasticsearch       | 9200          | HTTP      |
| Elasticsearch       | 9300          | TCP       |
| Kafka broker        | 9092          | TCP       |
| ZooKeeper           | 2181          | TCP       |
| Schema Registry     | 8081          | HTTP      |

---

## Recursos mínimos recomendados

| Recurso | Mínimo    |
|---------|-----------|
| CPU     | 2 vCPUs   |
| RAM     | 8 GB      |
| Swap    | 2 GB      |
| Disco   | 13 GB     |

---

## Preguntas por componente

### ¿Cómo sé si está sano?

| Componente       | Comando                                                  |
|------------------|----------------------------------------------------------|
| Frontend         | `curl -f http://localhost:9002/`                         |
| GMS              | `curl -f http://localhost:8080/health`                   |
| MySQL            | `docker exec datahub-mysql-1 mysqladmin ping -h localhost` |
| Elasticsearch    | `curl http://localhost:9200/_cluster/health`             |
| Kafka            | `docker exec datahub-kafka-broker-1 kafka-broker-api-versions --bootstrap-server localhost:9092` |
| ZooKeeper        | `echo ruok \| nc localhost 2181`                          |

### ¿Cómo se reinicia?

```bash
# Reiniciar un servicio específico
docker restart <nombre-contenedor>

# Ejemplo
docker restart datahub-datahub-gms-quickstart-1

# Reiniciar todo el stack
datahub docker quickstart
```

### ¿Qué logs tiene?

```bash
# Ver logs de un servicio
docker logs datahub-datahub-gms-quickstart-1 --tail=100 -f

# Ver logs de todos los servicios
docker compose -f ~/.datahub/quickstart/docker-compose.quickstart-profile.yml logs -f
```

### ¿Qué consume de CPU y memoria?

```bash
docker stats --no-stream
```

---

## Referencias

- [Documentación oficial DataHub](https://docs.datahub.com)
- [Docker Container Architecture](https://docs.datahub.com/docs/architecture/docker-containers)
- [Quickstart Guide](https://docs.datahub.com/docs/quickstart)
- [GitHub datahub-project](https://github.com/datahub-project/datahub)
