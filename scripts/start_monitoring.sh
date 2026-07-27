#!/bin/bash

# Script: start_monitoring.sh
# Descripción: Inicia el stack de observabilidad (Prometheus + Grafana + Loki + Alertmanager)
# Autor: Agustin | DataHub Platform Lab
# Uso: ./scripts/start_monitoring.sh

set -euo pipefail

# Colores
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}=== DataHub Monitoring Stack Startup ===${NC}\n"

# Verificar que estamos en el directorio correcto
if [[ ! -f "monitoring/docker-compose.yml" ]]; then
    echo -e "${RED}❌ Error: monitoring/docker-compose.yml no encontrado${NC}"
    echo "Ejecutar desde el directorio raíz del proyecto"
    exit 1
fi

# Verificar que DataHub está corriendo
echo -e "${YELLOW}[1/5]${NC} Verificando que DataHub está corriendo..."
if ! docker ps | grep -q "datahub-gms"; then
    echo -e "${RED}❌ DataHub no está corriendo${NC}"
    echo "Iniciar DataHub primero con: datahub docker quickstart"
    exit 1
fi
echo -e "${GREEN}✓${NC} DataHub está corriendo\n"

# Verificar red de Docker
echo -e "${YELLOW}[2/5]${NC} Verificando red Docker..."
if ! docker network ls | grep -q "datahub_datahub_network"; then
    echo -e "${YELLOW}⚠️  Red datahub_datahub_network no encontrada${NC}"
    echo "El stack de monitoreo se conectará solo a su red interna"
fi
echo -e "${GREEN}✓${NC} Verificación de red completa\n"

# Levantar stack de monitoreo
echo -e "${YELLOW}[3/5]${NC} Levantando stack de monitoreo..."
cd monitoring
docker compose up -d
cd ..
echo -e "${GREEN}✓${NC} Stack iniciado\n"

# Esperar a que los servicios estén listos
echo -e "${YELLOW}[4/5]${NC} Esperando a que los servicios estén listos..."
sleep 10

# Verificar estado
echo -e "${YELLOW}[5/5]${NC} Verificando estado de los servicios...\n"
cd monitoring
docker compose ps
cd ..

echo ""
echo -e "${GREEN}=== Stack de Monitoreo Iniciado ===${NC}\n"

# Verificar accesibilidad
echo "Verificando accesibilidad..."
GRAFANA_OK=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000 || echo "000")
PROMETHEUS_OK=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:9090 || echo "000")
ALERTMANAGER_OK=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:9093 || echo "000")

if [[ "$GRAFANA_OK" == "200" || "$GRAFANA_OK" == "302" ]]; then
    echo -e "${GREEN}✓${NC} Grafana: http://localhost:3000 (admin / datahub123)"
else
    echo -e "${RED}✗${NC} Grafana: No accesible (código: $GRAFANA_OK)"
fi

if [[ "$PROMETHEUS_OK" == "200" ]]; then
    echo -e "${GREEN}✓${NC} Prometheus: http://localhost:9090"
else
    echo -e "${RED}✗${NC} Prometheus: No accesible (código: $PROMETHEUS_OK)"
fi

if [[ "$ALERTMANAGER_OK" == "200" ]]; then
    echo -e "${GREEN}✓${NC} Alertmanager: http://localhost:9093"
else
    echo -e "${RED}✗${NC} Alertmanager: No accesible (código: $ALERTMANAGER_OK)"
fi

echo ""
echo -e "${GREEN}Siguiente paso:${NC}"
echo "1. Acceder a Grafana: http://localhost:3000"
echo "2. Ver Dashboard: DataHub Overview"
echo "3. Verificar targets: http://localhost:9090/targets"
echo "4. Ver logs: Grafana → Explore → Loki"
echo ""
echo "Para detener: cd monitoring && docker compose down"
echo ""
