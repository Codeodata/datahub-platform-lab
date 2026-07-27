#!/bin/bash

# Script: push-to-github.sh
# Descripción: Inicializa repo Git y pushea a GitHub
# Autor: Agustin | DataHub Platform Lab
# Uso: ./push-to-github.sh

set -euo pipefail

# Colores
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${GREEN}=== Subiendo DataHub Platform Lab a GitHub ===${NC}\n"

# Verificar que estamos en el directorio correcto
if [[ ! -f "README.md" ]]; then
    echo -e "${RED}❌ Error: README.md no encontrado${NC}"
    echo "Ejecutar desde el directorio raíz del proyecto"
    exit 1
fi

# Verificar que git está instalado
if ! command -v git &> /dev/null; then
    echo -e "${RED}❌ Error: git no está instalado${NC}"
    exit 1
fi

# Verificar que gh CLI está instalado (opcional)
if command -v gh &> /dev/null; then
    HAS_GH_CLI=true
    echo -e "${GREEN}✓${NC} GitHub CLI detectado\n"
else
    HAS_GH_CLI=false
    echo -e "${YELLOW}⚠️  GitHub CLI no detectado (se puede instalar después)${NC}\n"
fi

# Solicitar datos del repo
echo -e "${BLUE}Configuración del repositorio:${NC}\n"

read -p "Nombre del repo (default: datahub-platform-lab): " REPO_NAME
REPO_NAME=${REPO_NAME:-datahub-platform-lab}

read -p "¿Repo público o privado? (public/private, default: public): " REPO_VISIBILITY
REPO_VISIBILITY=${REPO_VISIBILITY:-public}

read -p "Usuario de GitHub (ej: codeodata): " GITHUB_USER

echo ""
echo -e "${YELLOW}Resumen:${NC}"
echo "  Repo: $GITHUB_USER/$REPO_NAME"
echo "  Visibilidad: $REPO_VISIBILITY"
echo ""
read -p "¿Continuar? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Operación cancelada"
    exit 0
fi

# Inicializar repo si no existe
if [[ ! -d ".git" ]]; then
    echo -e "\n${YELLOW}[1/6]${NC} Inicializando repositorio Git..."
    git init
    git branch -M main
    echo -e "${GREEN}✓${NC} Repo inicializado\n"
else
    echo -e "\n${YELLOW}[1/6]${NC} Repositorio Git ya existe"
    echo -e "${GREEN}✓${NC} Saltando inicialización\n"
fi

# Verificar .gitignore
echo -e "${YELLOW}[2/6]${NC} Verificando .gitignore..."
if [[ ! -f ".gitignore" ]]; then
    echo -e "${RED}❌ .gitignore no encontrado${NC}"
    exit 1
fi
echo -e "${GREEN}✓${NC} .gitignore presente\n"

# Agregar archivos
echo -e "${YELLOW}[3/6]${NC} Agregando archivos al staging..."
git add .
echo -e "${GREEN}✓${NC} Archivos agregados\n"

# Ver qué se va a commitear
echo -e "${BLUE}Archivos que se van a commitear:${NC}"
git status --short | head -20
TOTAL_FILES=$(git status --short | wc -l)
if [[ $TOTAL_FILES -gt 20 ]]; then
    echo "... y $((TOTAL_FILES - 20)) archivos más"
fi
echo ""

# Commit
echo -e "${YELLOW}[4/6]${NC} Creando commit inicial..."
git commit -m "Initial commit: DataHub Platform Lab

- Documentación completa de arquitectura y componentes
- 6 runbooks de troubleshooting (INC-001 a INC-006)
- Scripts operativos (backup, restore, healthcheck, restart, cleanup)
- CloudFormation template con auto-start
- Stack de observabilidad (Prometheus + Grafana + Loki + Alertmanager)
- Dashboard de Grafana pre-configurado
- 20+ reglas de alerting

Proyecto completo para demostrar capacidades de Platform Engineering."

echo -e "${GREEN}✓${NC} Commit creado\n"

# Crear repo en GitHub
echo -e "${YELLOW}[5/6]${NC} Creando repositorio en GitHub..."

if [[ "$HAS_GH_CLI" == true ]]; then
    echo "Usando GitHub CLI..."
    
    if gh repo create "$GITHUB_USER/$REPO_NAME" --"$REPO_VISIBILITY" --source=. --remote=origin --push; then
        echo -e "${GREEN}✓${NC} Repo creado y pusheado\n"
        PUSH_DONE=true
    else
        echo -e "${RED}❌ Error al crear repo con gh CLI${NC}"
        echo "Intentar manualmente..."
        PUSH_DONE=false
    fi
else
    echo -e "${YELLOW}⚠️  GitHub CLI no disponible${NC}"
    echo "Crear el repo manualmente en: https://github.com/new"
    echo ""
    read -p "Presionar ENTER cuando el repo esté creado..." 
    PUSH_DONE=false
fi

# Push manual si gh CLI falló o no está disponible
if [[ "$PUSH_DONE" == false ]]; then
    echo -e "\n${YELLOW}[6/6]${NC} Configurando remote y pusheando..."
    
    # Agregar remote
    if git remote | grep -q "origin"; then
        echo "Remote 'origin' ya existe, actualizando URL..."
        git remote set-url origin "https://github.com/$GITHUB_USER/$REPO_NAME.git"
    else
        git remote add origin "https://github.com/$GITHUB_USER/$REPO_NAME.git"
    fi
    
    # Push
    echo "Pusheando a GitHub..."
    if git push -u origin main; then
        echo -e "${GREEN}✓${NC} Push exitoso\n"
    else
        echo -e "${RED}❌ Error al pushear${NC}"
        echo ""
        echo "Si el repo no existe, crearlo primero:"
        echo "  https://github.com/new"
        echo ""
        echo "Luego ejecutar:"
        echo "  git remote set-url origin https://github.com/$GITHUB_USER/$REPO_NAME.git"
        echo "  git push -u origin main"
        exit 1
    fi
fi

# Resumen final
echo -e "${GREEN}╔════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  ✓ Repositorio subido exitosamente a GitHub       ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}URL del repo:${NC}"
echo "  https://github.com/$GITHUB_USER/$REPO_NAME"
echo ""
echo -e "${BLUE}Para clonar en WSL:${NC}"
echo "  cd /home/codeodata/projects"
echo "  git clone https://github.com/$GITHUB_USER/$REPO_NAME.git"
echo "  cd $REPO_NAME"
echo ""
echo -e "${BLUE}Siguiente paso:${NC}"
echo "  1. Verificar que el repo es visible: https://github.com/$GITHUB_USER/$REPO_NAME"
echo "  2. Clonar en WSL con el comando de arriba"
echo "  3. Configurar permisos: chmod +x scripts/*.sh"
echo ""
