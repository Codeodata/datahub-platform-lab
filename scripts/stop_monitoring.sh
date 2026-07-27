#!/bin/bash

# Script: stop_monitoring.sh
# Descripción: Detiene el stack de observabilidad preservando datos
# Autor: Agustin | DataHub Platform Lab
# Uso: ./scripts/stop_monitoring.sh [--clean]

set -euo pipefail

# Colores
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

CLEAN_DATA=false

# Parsear argumentos
if [[ "${1:-}" == "--clean" ]]; then
    CLEAN_DATA=true
    echo -e "${YELLOW}⚠️  Modo CLEAN activado - se eliminarán todos los datos${NC}"
    read -p "¿Confirmar? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "Operación cancelada"
        exit 0
    fi
fi

echo -e "${GREEN}=== Deteniendo Stack de Monitoreo ===${NC}\n"

# Verificar que estamos en el directorio correcto
if [[ ! -f "monitoring/docker-compose.yml" ]]; then
    echo -e "${RED}❌ Error: monitoring/docker-compose.yml no encontrado${NC}"
    echo "Ejecutar desde el directorio raíz del proyecto"
    exit 1
fi

cd monitoring

if [[ "$CLEAN_DATA" == true ]]; then
    echo "Deteniendo servicios y eliminando volúmenes..."
    docker compose down -v
    echo -e "${GREEN}✓${NC} Stack detenido y datos eliminados"
else
    echo "Deteniendo servicios (datos preservados)..."
    docker compose down
    echo -e "${GREEN}✓${NC} Stack detenido"
    echo ""
    echo "Los datos se preservaron en volúmenes Docker:"
    docker volume ls | grep monitoring || echo "(No hay volúmenes)"
    echo ""
    echo "Para eliminar datos también: ./scripts/stop_monitoring.sh --clean"
fi

cd ..

echo ""
echo -e "${GREEN}Stack de monitoreo detenido correctamente${NC}"
echo ""
