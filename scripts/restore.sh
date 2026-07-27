#!/bin/bash
# DataHub MySQL Restore Script
# Restaura un backup de MySQL y re-indexa en OpenSearch

set -e

BACKUP_FILE="$1"
CONTAINER_NAME="${CONTAINER_NAME:-datahub-mysql-1}"

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Verificar argumentos
if [ -z "$BACKUP_FILE" ]; then
    echo -e "${RED}Usage: $0 <backup_file.sql.gz>${NC}"
    echo ""
    echo "Available backups:"
    ls -lh ./backups/datahub_backup_*.sql.gz 2>/dev/null || echo "  No backups found in ./backups/"
    exit 1
fi

# Verificar que el archivo existe
if [ ! -f "$BACKUP_FILE" ]; then
    echo -e "${RED}Error: Backup file not found: $BACKUP_FILE${NC}"
    exit 1
fi

echo -e "${YELLOW}=== DataHub MySQL Restore ===${NC}"
echo "Backup file: $BACKUP_FILE"
echo "Container: $CONTAINER_NAME"
echo ""

# Verificar que el contenedor existe
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo -e "${RED}Error: Container $CONTAINER_NAME not found or not running${NC}"
    exit 1
fi

# Confirmar con el usuario
read -p "This will OVERWRITE the current database. Continue? [y/N] " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Restore cancelled."
    exit 0
fi

echo -e "${YELLOW}Restoring database...${NC}"

# Descomprimir y restaurar
if [[ "$BACKUP_FILE" == *.gz ]]; then
    gunzip -c "$BACKUP_FILE" | docker exec -i "$CONTAINER_NAME" mysql -u datahub -pdatahub datahub
else
    docker exec -i "$CONTAINER_NAME" mysql -u datahub -pdatahub datahub < "$BACKUP_FILE"
fi

echo -e "${GREEN}✓ Database restored${NC}"

# Contar registros restaurados
RECORD_COUNT=$(docker exec "$CONTAINER_NAME" mysql -u datahub -pdatahub datahub \
  -e "SELECT count(*) FROM metadata_aspect_v2;" 2>/dev/null | tail -n1)

echo "Records restored: $RECORD_COUNT"

# Re-indexar en OpenSearch
echo ""
echo -e "${YELLOW}Re-indexing in OpenSearch...${NC}"
echo "This may take several minutes depending on data size."

# Activar venv y ejecutar restore-indices
if [ -f ~/datahub-venv/bin/activate ]; then
    source ~/datahub-venv/bin/activate
    datahub docker quickstart --restore-indices
    echo -e "${GREEN}✓ Re-indexing completed${NC}"
else
    echo -e "${YELLOW}Warning: datahub-venv not found. Run manually:${NC}"
    echo "  datahub docker quickstart --restore-indices"
fi

echo ""
echo -e "${GREEN}Restore process completed.${NC}"
echo "Verify in the UI: http://localhost:9002"
