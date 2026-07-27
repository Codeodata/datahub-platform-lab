#!/bin/bash
# DataHub Log Rotation Script
# Archiva y comprime logs de DataHub para liberar espacio

set -e

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

LOG_ARCHIVE_DIR="${LOG_ARCHIVE_DIR:-./log_archives}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
KEEP_ARCHIVES=5  # Número de archivos comprimidos a mantener

echo -e "${YELLOW}=== DataHub Log Rotation ===${NC}"
echo "Timestamp: $TIMESTAMP"
echo ""

# Crear directorio de archivos si no existe
mkdir -p "$LOG_ARCHIVE_DIR"

# Función para rotar logs de un contenedor
rotate_container_logs() {
    local container=$1
    
    if ! docker ps --format '{{.Names}}' | grep -q "^${container}$"; then
        echo -e "${YELLOW}⚠${NC} $container: not running, skipping"
        return
    fi
    
    local log_file=$(docker inspect --format='{{.LogPath}}' "$container")
    
    if [ ! -f "$log_file" ]; then
        echo -e "${YELLOW}⚠${NC} $container: log file not found"
        return
    fi
    
    local size_before=$(du -h "$log_file" | cut -f1)
    
    # Copiar log actual a archivo
    local archive_file="$LOG_ARCHIVE_DIR/${container}_${TIMESTAMP}.log"
    cp "$log_file" "$archive_file"
    
    # Truncar el log original
    truncate -s 0 "$log_file"
    
    # Comprimir el archivo
    gzip "$archive_file"
    local compressed_size=$(du -h "${archive_file}.gz" | cut -f1)
    
    echo -e "${GREEN}✓${NC} $container: $size_before → archived ($compressed_size)"
}

# Rotar logs de cada contenedor
echo -e "${YELLOW}Rotating logs:${NC}"
rotate_container_logs "datahub-frontend-quickstart-1"
rotate_container_logs "datahub-datahub-gms-quickstart-1"
rotate_container_logs "datahub-mysql-1"
rotate_container_logs "datahub-opensearch-1"
rotate_container_logs "datahub-kafka-broker-1"
rotate_container_logs "datahub-datahub-actions-quickstart-1"

echo ""

# Limpiar archivos antiguos
ARCHIVE_COUNT=$(ls -1 "$LOG_ARCHIVE_DIR"/*.log.gz 2>/dev/null | wc -l)
if [ "$ARCHIVE_COUNT" -gt "$KEEP_ARCHIVES" ]; then
    echo -e "${YELLOW}Cleaning old archives (keeping last $KEEP_ARCHIVES)...${NC}"
    ls -t "$LOG_ARCHIVE_DIR"/*.log.gz | tail -n +$((KEEP_ARCHIVES + 1)) | xargs rm -f
    echo "Old archives removed."
    echo ""
fi

# Resumen
echo -e "${GREEN}Log rotation completed.${NC}"
echo "Archives stored in: $LOG_ARCHIVE_DIR"
ls -lh "$LOG_ARCHIVE_DIR" | tail -n +2 | head -"$KEEP_ARCHIVES"
