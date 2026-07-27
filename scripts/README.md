# Scripts de Operación — DataHub Platform Lab

Scripts operativos para administrar y mantener DataHub en producción.

---

## Scripts disponibles

| Script | Descripción | Uso |
|--------|-------------|-----|
| `backup.sh` | Backup completo de MySQL con compresión | `./backup.sh` |
| `restore.sh` | Restaura un backup y re-indexa | `./restore.sh backups/datahub_backup_YYYYMMDD_HHMMSS.sql.gz` |
| `healthcheck.sh` | Verifica estado de todos los componentes | `./healthcheck.sh` |
| `restart.sh` | Reinicia uno o todos los servicios | `./restart.sh <component>` |
| `cleanup.sh` | Limpia recursos Docker no utilizados | `./cleanup.sh` |
| `rotate_logs.sh` | Archiva y comprime logs de contenedores | `./rotate_logs.sh` |

---

## Fase 6 — Base de Datos (MySQL)

### backup.sh

Crea un backup completo de la base de datos MySQL de DataHub con mysqldump.

**Características:**
- Compresión gzip automática
- Timestamp en el nombre del archivo
- Mantiene los últimos 7 backups automáticamente
- Verifica que el backup no esté vacío
- Muestra cantidad de registros respaldados

**Uso:**
```bash
./backup.sh
```

**Personalización:**
```bash
# Cambiar directorio de backups
BACKUP_DIR=/path/to/backups ./backup.sh

# Especificar contenedor diferente
CONTAINER_NAME=my-mysql-container ./backup.sh
```

**Output esperado:**
```
=== DataHub MySQL Backup ===
Timestamp: 20260727_153045
Container: datahub-mysql-1
Creating backup...
✓ Backup completed successfully
File: ./backups/datahub_backup_20260727_153045.sql.gz
Size: 2.3M
Records backed up: 5004
```

---

### restore.sh

Restaura un backup de MySQL y ejecuta re-indexación en OpenSearch.

**Características:**
- Descompresión automática de archivos .gz
- Confirmación antes de sobrescribir
- Re-indexación automática en OpenSearch
- Verifica cantidad de registros restaurados

**Uso:**
```bash
./restore.sh backups/datahub_backup_20260727_153045.sql.gz
```

**Flujo:**
1. Pide confirmación (SOBRESCRIBE la BD actual)
2. Restaura el backup en MySQL
3. Ejecuta `datahub docker quickstart --restore-indices`
4. Verifica cantidad de registros

**Output esperado:**
```
=== DataHub MySQL Restore ===
Backup file: backups/datahub_backup_20260727_153045.sql.gz
Container: datahub-mysql-1

This will OVERWRITE the current database. Continue? [y/N] y
Restoring database...
✓ Database restored
Records restored: 5004

Re-indexing in OpenSearch...
This may take several minutes depending on data size.
✓ Re-indexing completed

Restore process completed.
Verify in the UI: http://localhost:9002
```

---

## Fase 8 — Automatización Operativa

### healthcheck.sh

Verifica el estado de todos los componentes de DataHub.

**Verifica:**
- Estado de contenedores (running/healthy)
- Endpoints HTTP (Frontend, GMS, OpenSearch)
- Cantidad de registros en MySQL
- Cantidad de datasets indexados en OpenSearch

**Uso:**
```bash
./healthcheck.sh
```

**Exit codes:**
- `0` — Todos los checks pasaron
- `1` — Algún check falló

**Output esperado:**
```
=== DataHub Health Check ===
Timestamp: Sun Jul 27 15:45:23 UTC 2026

Containers:
✓ datahub-frontend-quickstart-1: running (healthy)
✓ datahub-datahub-gms-quickstart-1: running (healthy)
✓ datahub-mysql-1: running (healthy)
✓ datahub-opensearch-1: running (healthy)
✓ datahub-kafka-broker-1: running (healthy)
✓ datahub-datahub-actions-quickstart-1: running (no-healthcheck)

HTTP Endpoints:
✓ Frontend (9002): accessible
✓ GMS Health (8080): accessible
✓ OpenSearch (9200): yellow

Data:
✓ MySQL records: 5004
✓ OpenSearch datasets indexed: 30

=== All checks passed ===
```

**Uso en monitoreo:**
```bash
# Ejecutar cada 5 minutos con cron
*/5 * * * * /path/to/healthcheck.sh >> /var/log/datahub-health.log 2>&1
```

---

### restart.sh

Reinicia uno o todos los servicios de DataHub de forma ordenada.

**Componentes disponibles:**
- `all` — Reinicia todo el stack en orden correcto
- `frontend` — Solo el frontend UI
- `gms` — Solo el Metadata Service
- `mysql`, `opensearch`, `kafka`, `actions`

**Uso:**
```bash
# Reiniciar solo el GMS
./restart.sh gms

# Reiniciar todo
./restart.sh all
```

**Orden de reinicio (all):**
1. MySQL, OpenSearch, Kafka (datos y bus)
2. Espera 10 segundos
3. GMS (depende de los anteriores)
4. Espera 5 segundos
5. Frontend y Actions

**Output esperado:**
```
=== Restarting all DataHub services ===
Restarting datahub-mysql-1...
✓ datahub-mysql-1 restarted
Restarting datahub-opensearch-1...
✓ datahub-opensearch-1 restarted
...
✓ All services restarted

Wait ~60 seconds for GMS to become healthy, then check:
  docker ps
  ./healthcheck.sh
```

---

### cleanup.sh

Limpia recursos Docker no utilizados para liberar espacio en disco.

**Limpia:**
- Contenedores detenidos
- Imágenes sin usar
- Volúmenes huérfanos
- Build cache
- Trunca logs de contenedores activos

**Uso:**
```bash
./cleanup.sh
```

**Flujo:**
1. Muestra uso de disco actual
2. Pide confirmación
3. Ejecuta limpieza
4. Muestra espacio recuperado

**Output esperado:**
```
=== DataHub Cleanup Script ===

Before cleanup:
Disk usage:
/dev/root        39G   20G   19G  52% /

Docker disk usage:
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          9         6         14.34GB   3.275GB (22%)
Containers      6         6         2.512GB   0B (0%)
Local Volumes   4         4         1.74GB    0B (0%)
Build Cache     0         0         0B        0B

Proceed with cleanup? This will remove unused Docker resources. [y/N] y
Cleaning up...

Removing stopped containers...
Total reclaimed space: 40.74MB
...
✓ Cleanup completed

After cleanup:
Disk usage:
/dev/root        39G   17G   22G  44% /
```

---

### rotate_logs.sh

Archiva y comprime logs de contenedores Docker.

**Características:**
- Copia logs actuales a archivos con timestamp
- Comprime con gzip
- Trunca los logs originales (libera espacio)
- Mantiene los últimos 5 archivos comprimidos
- No detiene los contenedores

**Uso:**
```bash
./rotate_logs.sh
```

**Personalización:**
```bash
# Cambiar directorio de archivos
LOG_ARCHIVE_DIR=/var/log/datahub_archives ./rotate_logs.sh

# Mantener más archivos
KEEP_ARCHIVES=10 ./rotate_logs.sh
```

**Output esperado:**
```
=== DataHub Log Rotation ===
Timestamp: 20260727_154530

Rotating logs:
✓ datahub-frontend-quickstart-1: 156M → archived (8.3M)
✓ datahub-datahub-gms-quickstart-1: 523M → archived (12M)
✓ datahub-mysql-1: 45M → archived (2.1M)
...

Log rotation completed.
Archives stored in: ./log_archives
-rw-r--r-- 1 ubuntu ubuntu  12M Jul 27 15:45 datahub-datahub-gms-quickstart-1_20260727_154530.log.gz
-rw-r--r-- 1 ubuntu ubuntu 8.3M Jul 27 15:45 datahub-frontend-quickstart-1_20260727_154530.log.gz
...
```

---

## Uso en producción

### Cron jobs recomendados

```bash
# Backup diario a las 2 AM
0 2 * * * /path/to/scripts/backup.sh >> /var/log/datahub-backup.log 2>&1

# Healthcheck cada 5 minutos
*/5 * * * * /path/to/scripts/healthcheck.sh >> /var/log/datahub-health.log 2>&1

# Rotación de logs semanal (domingos a las 3 AM)
0 3 * * 0 /path/to/scripts/rotate_logs.sh >> /var/log/datahub-rotation.log 2>&1

# Cleanup mensual (primer día del mes a las 4 AM)
0 4 1 * * /path/to/scripts/cleanup.sh >> /var/log/datahub-cleanup.log 2>&1
```

### Permisos

Todos los scripts necesitan permisos de ejecución:

```bash
chmod +x scripts/*.sh
```

---

## Referencias

- [MySQL Backup Best Practices](https://dev.mysql.com/doc/refman/8.0/en/backup-methods.html)
- [Docker Logging](https://docs.docker.com/config/containers/logging/)
- [DataHub Troubleshooting](https://datahubproject.io/docs/troubleshooting)
