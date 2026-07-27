#!/bin/bash
# DataHub Health Check Script
# Verifica el estado de todos los componentes de DataHub

set -e

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

FAILED=0

echo -e "${BLUE}=== DataHub Health Check ===${NC}"
echo "Timestamp: $(date)"
echo ""

# Función para verificar un contenedor
check_container() {
    local container_name=$1
    local expected_status=$2
    
    if docker ps --format '{{.Names}}' | grep -q "^${container_name}$"; then
        local status=$(docker inspect --format='{{.State.Status}}' "$container_name")
        local health=$(docker inspect --format='{{if .State.Health}}{{.State.Health.Status}}{{else}}no-healthcheck{{end}}' "$container_name")
        
        if [ "$status" == "running" ] && ([ "$health" == "healthy" ] || [ "$health" == "no-healthcheck" ]); then
            echo -e "${GREEN}✓${NC} $container_name: $status ($health)"
        else
            echo -e "${RED}✗${NC} $container_name: $status ($health)"
            FAILED=1
        fi
    else
        echo -e "${RED}✗${NC} $container_name: not found"
        FAILED=1
    fi
}

# Verificar contenedores principales
echo -e "${YELLOW}Containers:${NC}"
check_container "datahub-frontend-quickstart-1" "running"
check_container "datahub-datahub-gms-quickstart-1" "running"
check_container "datahub-mysql-1" "running"
check_container "datahub-opensearch-1" "running"
check_container "datahub-kafka-broker-1" "running"
check_container "datahub-datahub-actions-quickstart-1" "running"

echo ""

# Verificar endpoints HTTP
echo -e "${YELLOW}HTTP Endpoints:${NC}"

# Frontend
if curl -f -s http://localhost:9002/ > /dev/null; then
    echo -e "${GREEN}✓${NC} Frontend (9002): accessible"
else
    echo -e "${RED}✗${NC} Frontend (9002): not accessible"
    FAILED=1
fi

# GMS Health
if curl -f -s http://localhost:8080/health > /dev/null; then
    echo -e "${GREEN}✓${NC} GMS Health (8080): accessible"
else
    echo -e "${RED}✗${NC} GMS Health (8080): not accessible"
    FAILED=1
fi

# OpenSearch
if curl -f -s http://localhost:9200/_cluster/health > /dev/null; then
    local es_status=$(curl -s http://localhost:9200/_cluster/health | grep -o '"status":"[^"]*"' | cut -d'"' -f4)
    if [ "$es_status" == "green" ] || [ "$es_status" == "yellow" ]; then
        echo -e "${GREEN}✓${NC} OpenSearch (9200): $es_status"
    else
        echo -e "${RED}✗${NC} OpenSearch (9200): $es_status"
        FAILED=1
    fi
else
    echo -e "${RED}✗${NC} OpenSearch (9200): not accessible"
    FAILED=1
fi

echo ""

# Verificar datos en MySQL
echo -e "${YELLOW}Data:${NC}"
if docker ps --format '{{.Names}}' | grep -q "^datahub-mysql-1$"; then
    RECORD_COUNT=$(docker exec datahub-mysql-1 mysql -u datahub -pdatahub datahub \
      -e "SELECT count(*) FROM metadata_aspect_v2;" 2>/dev/null | tail -n1)
    echo -e "${GREEN}✓${NC} MySQL records: $RECORD_COUNT"
else
    echo -e "${RED}✗${NC} MySQL: cannot query"
    FAILED=1
fi

# Verificar índices en OpenSearch
if curl -f -s http://localhost:9200/_cat/indices > /dev/null; then
    DATASET_COUNT=$(curl -s http://localhost:9200/datasetindex_v2/_count 2>/dev/null | grep -o '"count":[0-9]*' | cut -d':' -f2)
    if [ -n "$DATASET_COUNT" ]; then
        echo -e "${GREEN}✓${NC} OpenSearch datasets indexed: $DATASET_COUNT"
    else
        echo -e "${YELLOW}⚠${NC} OpenSearch dataset index: empty or not found"
    fi
else
    echo -e "${RED}✗${NC} OpenSearch: cannot query indices"
    FAILED=1
fi

echo ""

# Resumen
if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}=== All checks passed ===${NC}"
    exit 0
else
    echo -e "${RED}=== Some checks failed ===${NC}"
    echo "Check logs with: docker logs <container-name>"
    exit 1
fi
