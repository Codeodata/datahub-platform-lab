#!/bin/bash
# DataHub MySQL Backup Script
# Crea un backup completo de la base de datos MySQL de DataHub

set -e

BACKUP_DIR="${BACKUP_DIR:-./backups}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="$BACKUP_DIR/datahub_backup_$TIMESTAMP.sql"
CONTAINER_NAME="${CONTAINER_NAME:-datahub-mysql-1}"

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}=== DataHub MySQL Backup ===${NC}"
echo "Timestamp: $TIMESTAMP"
echo "Container: $CONTAINER_NAME"

# Verificar que el contenedor existe y está corriendo
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo -e "${RED}Error: Container $CONTAINER_NAME not found or not running${NC}"
    exit 1
fi

# Crear directorio de backup si no existe
mkdir -p "$BACKUP_DIR"

echo -e "${YELLOW}Creating backup...${NC}"

# Hacer el backup
docker exec "$CONTAINER_NAME" mysqldump \
  -u datahub \
  -pdatahub \
  --single-transaction \
  --quick \
  --lock-tables=false \
  datahub > "$BACKUP_FILE"

# Verificar que el backup se creó
if [ ! -s "$BACKUP_FILE" ]; then
    echo -e "${RED}Error: Backup file is empty or was not created${NC}"
    exit 1
fi

# Comprimir el backup
gzip "$BACKUP_FILE"
BACKUP_FILE="${BACKUP_FILE}.gz"

# Tamaño del backup
BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)

echo -e "${GREEN}✓ Backup completed successfully${NC}"
echo "File: $BACKUP_FILE"
echo "Size: $BACKUP_SIZE"

# Contar registros en la BD (para verificación)
RECORD_COUNT=$(docker exec "$CONTAINER_NAME" mysql -u datahub -pdatahub datahub \
  -e "SELECT count(*) FROM metadata_aspect_v2;" 2>/dev/null | tail -n1)

echo "Records backed up: $RECORD_COUNT"

# Limpiar backups antiguos (mantener últimos 7)
BACKUP_COUNT=$(ls -1 "$BACKUP_DIR"/datahub_backup_*.sql.gz 2>/dev/null | wc -l)
if [ "$BACKUP_COUNT" -gt 7 ]; then
    echo -e "${YELLOW}Cleaning old backups (keeping last 7)...${NC}"
    ls -t "$BACKUP_DIR"/datahub_backup_*.sql.gz | tail -n +8 | xargs rm -f
    echo "Old backups removed."
fi

echo -e "${GREEN}Backup process completed.${NC}"
