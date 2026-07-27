#!/bin/bash
# DataHub Restart Script
# Reinicia uno o todos los contenedores de DataHub

set -e

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

COMPONENT="$1"

usage() {
    echo "Usage: $0 <component>"
    echo ""
    echo "Components:"
    echo "  all         - Restart all DataHub services"
    echo "  frontend    - Frontend UI (port 9002)"
    echo "  gms         - Metadata Service (port 8080)"
    echo "  mysql       - MySQL database"
    echo "  opensearch  - OpenSearch (port 9200)"
    echo "  kafka       - Kafka broker"
    echo "  actions     - DataHub Actions framework"
    echo ""
    echo "Example: $0 gms"
    exit 1
}

if [ -z "$COMPONENT" ]; then
    usage
fi

restart_container() {
    local container=$1
    echo -e "${YELLOW}Restarting $container...${NC}"
    docker restart "$container"
    echo -e "${GREEN}✓ $container restarted${NC}"
}

case "$COMPONENT" in
    all)
        echo -e "${YELLOW}=== Restarting all DataHub services ===${NC}"
        docker restart datahub-mysql-1
        docker restart datahub-opensearch-1
        docker restart datahub-kafka-broker-1
        sleep 10
        docker restart datahub-datahub-gms-quickstart-1
        sleep 5
        docker restart datahub-frontend-quickstart-1
        docker restart datahub-datahub-actions-quickstart-1
        echo -e "${GREEN}✓ All services restarted${NC}"
        echo ""
        echo "Wait ~60 seconds for GMS to become healthy, then check:"
        echo "  docker ps"
        echo "  ./healthcheck.sh"
        ;;
    frontend)
        restart_container "datahub-frontend-quickstart-1"
        ;;
    gms)
        restart_container "datahub-datahub-gms-quickstart-1"
        echo "Wait ~60 seconds for GMS to become healthy"
        ;;
    mysql)
        restart_container "datahub-mysql-1"
        echo "Services depending on MySQL may need restart"
        ;;
    opensearch)
        restart_container "datahub-opensearch-1"
        echo "GMS may need restart to reconnect"
        ;;
    kafka)
        restart_container "datahub-kafka-broker-1"
        echo "Consumers may need restart to reconnect"
        ;;
    actions)
        restart_container "datahub-datahub-actions-quickstart-1"
        ;;
    *)
        echo -e "${RED}Unknown component: $COMPONENT${NC}"
        usage
        ;;
esac
