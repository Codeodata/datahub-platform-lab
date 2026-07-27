#!/bin/bash
# DataHub Cleanup Script
# Limpia recursos no utilizados y libera espacio en disco

set -e

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}=== DataHub Cleanup Script ===${NC}"
echo ""

# Función para mostrar espacio en disco
show_disk_usage() {
    echo -e "${YELLOW}Disk usage:${NC}"
    df -h / | tail -1
    echo ""
    echo -e "${YELLOW}Docker disk usage:${NC}"
    docker system df
    echo ""
}

# Mostrar uso actual
echo "Before cleanup:"
show_disk_usage

# Confirmar
read -p "Proceed with cleanup? This will remove unused Docker resources. [y/N] " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cleanup cancelled."
    exit 0
fi

echo -e "${YELLOW}Cleaning up...${NC}"
echo ""

# Limpiar contenedores detenidos
echo "Removing stopped containers..."
STOPPED=$(docker container prune -f 2>&1 | grep -o 'Total reclaimed space: [^$]*' || echo "Total reclaimed space: 0B")
echo "$STOPPED"

# Limpiar imágenes sin usar
echo ""
echo "Removing unused images..."
IMAGES=$(docker image prune -a -f 2>&1 | grep -o 'Total reclaimed space: [^$]*' || echo "Total reclaimed space: 0B")
echo "$IMAGES"

# Limpiar volúmenes huérfanos
echo ""
echo "Removing unused volumes..."
VOLUMES=$(docker volume prune -f 2>&1 | grep -o 'Total reclaimed space: [^$]*' || echo "Total reclaimed space: 0B")
echo "$VOLUMES"

# Limpiar build cache
echo ""
echo "Removing build cache..."
BUILD=$(docker builder prune -a -f 2>&1 | grep -o 'Total reclaimed space: [^$]*' || echo "Total reclaimed space: 0B")
echo "$BUILD"

# Limpiar logs de contenedores (truncar, no eliminar)
echo ""
echo "Truncating container logs..."
for container in $(docker ps -q); do
    container_name=$(docker inspect --format='{{.Name}}' "$container" | sed 's/\///')
    log_file=$(docker inspect --format='{{.LogPath}}' "$container")
    if [ -f "$log_file" ]; then
        log_size_before=$(du -h "$log_file" | cut -f1)
        truncate -s 0 "$log_file"
        echo "  $container_name: $log_size_before → 0B"
    fi
done

echo ""
echo -e "${GREEN}✓ Cleanup completed${NC}"
echo ""

# Mostrar uso después
echo "After cleanup:"
show_disk_usage

echo -e "${GREEN}Cleanup finished successfully.${NC}"
