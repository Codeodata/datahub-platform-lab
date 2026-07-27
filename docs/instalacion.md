# Instalación de DataHub — Laboratorio Manual

## Prerrequisitos

| Herramienta        | Versión mínima | Verificación                  |
|--------------------|---------------|-------------------------------|
| Docker Desktop     | 24.x          | `docker version`              |
| Docker Compose     | v2.x          | `docker compose version`      |
| Python             | 3.10+         | `python3 --version`           |
| DataHub CLI        | latest        | `datahub version`             |
| RAM disponible     | 8 GB          | Docker Desktop → Settings → Resources |
| Disco libre        | 15 GB         |                               |

### Configurar recursos en Docker Desktop

Antes de instalar, asegurarse de que Docker tenga suficientes recursos:

1. Abrir Docker Desktop → Settings → Resources
2. Asignar: CPUs ≥ 2, Memory ≥ 8 GB, Swap ≥ 2 GB, Disk ≥ 13 GB
3. Apply & Restart

---

## Paso 1 — Instalar el DataHub CLI

```bash
pip install --upgrade acryl-datahub
datahub version
```

---

## Paso 2 — Levantar DataHub

```bash
datahub docker quickstart
```

Esto descarga el `docker-compose.quickstart-profile.yml` desde GitHub, pull de imágenes y levanta todos los servicios.

El proceso toma entre 3 y 10 minutos dependiendo de la conexión y hardware.

### Output esperado al finalizar

```
✔ Container datahub-mysql-1                       Healthy
✔ Container datahub-opensearch-1                  Healthy
✔ Container datahub-kafka-broker-1                Healthy
✔ Container datahub-system-update-quickstart-1    Exited
✔ Container datahub-datahub-gms-quickstart-1      Healthy
✔ Container datahub-frontend-quickstart-1         Started
✔ Container datahub-datahub-actions-quickstart-1  Started
✔ DataHub is now running
```

---

## Paso 3 — Verificar

```bash
# Ver todos los contenedores corriendo
docker ps

# Verificar salud de GMS
curl http://localhost:8080/health

# Verificar frontend
curl -I http://localhost:9002
```

Navegar a: **http://localhost:9002**

Credenciales por defecto:
- Usuario: `datahub`
- Contraseña: `datahub`

---

## Paso 4 — Cargar datos de ejemplo (opcional)

```bash
datahub init --username datahub --password datahub
datahub datapack load showcase-ecommerce
```

Carga ~1050 entidades de ejemplo (Snowflake, Looker, PowerBI, Tableau) con linaje y governance.

---

## Comandos de gestión

```bash
# Detener
datahub docker quickstart --stop

# Reiniciar (conserva datos)
datahub docker quickstart

# Backup de MySQL
datahub docker quickstart --backup

# Restaurar desde backup
datahub docker quickstart --restore

# Destruir todo (borra datos)
datahub docker nuke
```

---

## Problemas encontrados y soluciones

| # | Problema | Causa | Solución |
|---|----------|-------|----------|
| 1 | GMS tarda mucho en arrancar | MySQL o Elasticsearch no estaban healthy aún | Esperar 2-3 min más, es normal. El GMS espera a sus dependencias. |
| 2 | Puerto 9092 ya en uso | Kafka local instalado en el host | `netstat -ano \| findstr :9092` y detener el proceso conflictivo |
| 3 | `docker ps` muestra contenedores en Restarting | Memoria insuficiente | Aumentar RAM en Docker Desktop a ≥ 8 GB |
| 4 | Frontend carga pero muestra error 503 | GMS no healthcheck completo | Esperar, luego `docker restart datahub-datahub-gms-quickstart-1` |
| 5 | `datahub: command not found` | CLI no en PATH | `pip install --upgrade acryl-datahub`, verificar PATH del venv |
| 6 | Elasticsearch sale con código 137 | OOM killer, poca RAM | Reducir heap de ES: `ES_JAVA_OPTS=-Xms512m -Xmx512m` en compose |

---

## Tiempo de instalación

| Etapa                        | Tiempo aproximado |
|------------------------------|------------------|
| Instalación del CLI          | 2 min            |
| Pull de imágenes Docker      | 5–15 min         |
| Arranque de contenedores     | 3–8 min          |
| **Total primera instalación**| **10–25 min**    |
| Arranque posterior (sin pull)| 2–4 min          |

---

## Verificación final

```bash
# Todos los contenedores deben estar Up
docker ps --format "table {{.Names}}\t{{.Status}}"

# GMS health endpoint
curl http://localhost:8080/health
# Esperado: {"status":"UP"}

# Frontend accesible
curl -s -o /dev/null -w "%{http_code}" http://localhost:9002
# Esperado: 200
```

---

## Archivos relevantes

El CLI descarga el compose a:
```
~/.datahub/quickstart/docker-compose.quickstart-profile.yml
~/.datahub/quickstart/.local-secrets.env
```

Para personalizar la instalación:
```bash
datahub docker quickstart --quickstart-compose-file ./mi-compose.yml
```
