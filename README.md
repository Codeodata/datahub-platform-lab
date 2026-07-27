# DataHub Platform Lab

Un laboratorio completo de DataHub (plataforma de metadatos open-source similar a Collibra) con énfasis en operación, troubleshooting, automatización e infraestructura como código.

**Objetivo:** Aprender a operar una plataforma de metadatos moderna desde cero — no solo usarla, sino entenderla, mantenerla y automatizarla.

---

## 🎯 Sobre este proyecto

Un lab hands-on para profundizar en **Platform Engineering** y operación de sistemas distribuidos:

- ✓ **Operación práctica** — Más allá de levantar la plataforma: mantenerla en producción
- ✓ **Troubleshooting real** — 6 incidentes documentados con root cause analysis
- ✓ **Infraestructura como código** — CloudFormation con systemd auto-start
- ✓ **Automatización operativa** — Scripts de backup, healthcheck, restart, cleanup
- ✓ **Observabilidad** — Stack completo con Prometheus, Grafana, Loki y Alertmanager

---

## 🏗️ Arquitectura

```
Usuario/Browser → DataHub Frontend (React, :9002)
                        ↓  GraphQL/REST
                   DataHub GMS (Spring Boot, :8080)
                        ↓
        ┌───────────────┼───────────────────┐
        ↓               ↓                   ↓
    MySQL          OpenSearch            Kafka
   (:3306)          (:9200)             (:9092)
  [Storage]        [Search]          [Event Bus]
                                          ↓
                              MAE/MCE Consumers + Actions
```

**Componentes:**
- **Frontend** — React UI para explorar metadatos
- **GMS** — Generalized Metadata Service (API central)
- **MySQL** — Almacenamiento primario (source of truth)
- **OpenSearch** — Índice de búsqueda y grafo de linaje
- **Kafka** — Bus de eventos para desacoplar productores y consumidores
- **MAE/MCE Consumers** — Procesan eventos y actualizan índices
- **Actions** — Framework de automatización y reacciones a eventos

Ver [docs/arquitectura.md](docs/arquitectura.md) para detalles completos.

---

## 📂 Estructura del Proyecto

```
datahub-platform-lab/
├── docs/
│   ├── arquitectura.md              # Componentes, puertos, flujo de datos
│   ├── aws-ec2-setup.md             # Despliegue manual en AWS (Fase 9)
│   ├── componentes.md               # Referencia técnica de cada contenedor
│   ├── instalacion.md               # Guía de instalación local
│   ├── logs.md                      # Análisis de logs por componente
│   ├── uso.md                       # Guía de uso de la plataforma
│   ├── troubleshooting.md           # Guía general de troubleshooting
│   ├── monitoreo.md                 # Observabilidad con Prometheus/Grafana
│   └── runbooks/
│       ├── INC-001-vpc-not-found.md
│       ├── INC-002-disco-lleno.md
│       ├── INC-003-indices-vacios.md
│       ├── INC-004-mae-consumer-trabado.md
│       ├── INC-005-userdata-lento.md
│       └── INC-006-upgrade-dialogo-interactivo.md
├── scripts/
│   ├── backup.sh                    # Backup de MySQL con compresión
│   ├── restore.sh                   # Restore + re-indexación
│   ├── healthcheck.sh               # Verifica estado de todos los componentes
│   ├── restart.sh                   # Reinicia servicios ordenadamente
│   ├── cleanup.sh                   # Libera espacio en disco
│   └── rotate_logs.sh               # Archiva y comprime logs
├── monitoring/
│   ├── prometheus/
│   ├── grafana/
│   ├── loki/
│   └── alertmanager/
├── cloudformation/
│   ├── datahub-lab.yaml             # Stack completo con auto-start
│   └── README.md                    # Guía de uso de CloudFormation
├── terraform/                       # (Pendiente - Fase 10 alternativa)
├── kubernetes/                      # (Pendiente - Fase 11)
├── .github/workflows/               # (Pendiente - Fase 12)
└── README.md                        # Este archivo
```

---

## 🚀 Quick Start

### Opción A — CloudFormation (recomendado)

Crea toda la infraestructura en AWS con un solo comando:

```bash
aws cloudformation create-stack \
  --stack-name datahub-lab \
  --template-body file://cloudformation/datahub-lab.yaml \
  --parameters ParameterKey=KeyPairName,ParameterValue=datahub-lab \
  --region us-east-1

# Esperar ~5 minutos
aws cloudformation wait stack-create-complete --stack-name datahub-lab

# Obtener IP pública
aws cloudformation describe-stacks \
  --stack-name datahub-lab \
  --query 'Stacks[0].Outputs[?OutputKey==`DataHubURL`].OutputValue' \
  --output text
```

DataHub arranca automáticamente vía systemd. Acceder en 15-20 minutos en `http://<PUBLIC_IP>:9002`.

Ver [cloudformation/README.md](cloudformation/README.md) para más detalles.

### Opción B — Local con Docker (requiere 8 GB RAM)

```bash
pip install acryl-datahub
datahub docker quickstart
```

Acceder en `http://localhost:9002` (usuario: `datahub`, contraseña: `datahub`).

---

## 📚 Fases del Lab

| Fase | Descripción | Estado | Tiempo |
|------|-------------|--------|--------|
| **0** | Investigación de arquitectura | ✅ | 1 día |
| **1** | Instalación manual local | ⊗ | Salteada (RAM insuficiente) |
| **2** | Exploración de la plataforma | ✅ | 2 horas |
| **3** | Mapeo de contenedores | ✅ | Documentado |
| **4** | Análisis de logs | ✅ | Documentado |
| **5** | Troubleshooting | ✅ | 6 runbooks |
| **6** | Scripts de base de datos | ✅ | backup/restore |
| **7** | Observabilidad | ✅ | Prometheus + Grafana + Loki |
| **8** | Automatización operativa | ✅ | 6 scripts |
| **9** | AWS Manual | ✅ | EC2 + EBS |
| **10** | CloudFormation (IaC) | ✅ | Auto-start |
| **11** | Kubernetes | 🔄 | Pendiente |
| **12** | CI/CD | 🔄 | Pendiente |

---

## 🛠️ Scripts Operativos

| Script | Propósito | Uso |
|--------|-----------|-----|
| `backup.sh` | Backup de MySQL comprimido | `./scripts/backup.sh` |
| `restore.sh` | Restaurar backup + re-indexar | `./scripts/restore.sh backups/file.sql.gz` |
| `healthcheck.sh` | Verificar estado de todos los componentes | `./scripts/healthcheck.sh` |
| `restart.sh` | Reiniciar uno o todos los servicios | `./scripts/restart.sh gms` |
| `cleanup.sh` | Liberar espacio en disco | `./scripts/cleanup.sh` |
| `rotate_logs.sh` | Archivar y comprimir logs | `./scripts/rotate_logs.sh` |

Todos con validaciones, colores en output y documentación completa en [scripts/README.md](scripts/README.md).

---

## 🔥 Incidentes Resueltos (Runbooks)

Durante el desarrollo del lab se encontraron y resolvieron 6 incidentes reales, todos documentados:

| ID | Incidente | Severidad | Lección Aprendida |
|----|-----------|-----------|-------------------|
| [INC-001](docs/runbooks/INC-001-vpc-not-found.md) | VPC default no encontrada | Media | Siempre especificar VPC ID explícitamente |
| [INC-002](docs/runbooks/INC-002-disco-lleno.md) | Disco lleno impide arranque | Alta | Dimensionar con margen del 50% |
| [INC-003](docs/runbooks/INC-003-indices-vacios.md) | Índices de OpenSearch vacíos | Alta | MySQL es source of truth, OpenSearch es índice |
| [INC-004](docs/runbooks/INC-004-mae-consumer-trabado.md) | MAE Consumer trabado | Alta | Validar progreso de indexación |
| [INC-005](docs/runbooks/INC-005-userdata-lento.md) | UserData tarda 30+ minutos | Media | Eliminar `apt-get upgrade` del UserData |
| [INC-006](docs/runbooks/INC-006-upgrade-dialogo-interactivo.md) | Diálogo interactivo en upgrade | Media | Usar `DEBIAN_FRONTEND=noninteractive` |

Ver [docs/runbooks/](docs/runbooks/) para procedimientos completos de diagnóstico y resolución.

---

## 📊 Observabilidad

Stack de monitoreo con Prometheus, Grafana, Loki y Alertmanager para observar DataHub en producción:

- **Prometheus** — Métricas de contenedores, CPU, RAM, disco
- **Grafana** — Dashboards visuales
- **Loki** — Agregación de logs
- **Alertmanager** — Alertas por Slack/email

Ver [docs/monitoreo.md](docs/monitoreo.md) para instalación y configuración.

---

## 🎓 Lo que aprendí

### Arquitectura y Componentes
- Cómo fluyen los metadatos desde la ingestion hasta la UI
- El rol crítico del MAE Consumer en la indexación
- MySQL como source of truth vs OpenSearch como índice
- Kafka como bus de desacoplamiento entre productores y consumidores

### Troubleshooting
- Diagnosticar desincronizaciones entre MySQL y OpenSearch
- Analizar logs de múltiples servicios Java y contenedores Docker
- Usar Kafka consumer groups para detectar lag y problemas de procesamiento
- Identificar cuellos de botella de disco, RAM y CPU

### Infraestructura
- Dimensionar recursos (CPU, RAM, disco) para una plataforma Java pesada
- Ampliar volúmenes EBS en caliente sin downtime
- Crear Security Groups con reglas mínimas necesarias
- UserData de CloudFormation con systemd para auto-start

### Automatización
- Scripts operativos con validaciones y colores
- CloudFormation para reproducibilidad completa
- Systemd services para arranque automático
- Manejo de diálogos interactivos en scripts automatizados

---

## 🔧 Casos de Uso

Este lab es útil para:

- **Aprender operación de sistemas distribuidos** — DataHub combina múltiples tecnologías (MySQL, OpenSearch, Kafka, Spring Boot, React)
- **Practicar troubleshooting** — Los 6 runbooks documentan problemas reales encontrados y cómo resolverlos
- **Entender arquitecturas de metadatos** — Cómo fluyen los datos desde ingestion hasta visualización
- **Automatización de infraestructura** — IaC con CloudFormation, scripts operativos
- **Observabilidad y monitoreo** — Stack completo de Prometheus/Grafana/Loki

---

## 🔗 Referencias

- [DataHub Official Docs](https://datahubproject.io/docs/)
- [DataHub GitHub](https://github.com/datahub-project/datahub)
- [Docker Best Practices](https://docs.docker.com/develop/dev-best-practices/)
- [AWS CloudFormation Docs](https://docs.aws.amazon.com/cloudformation/)
- [Kafka Operations](https://kafka.apache.org/documentation/#operations)

---

## 📝 Licencia

Este es un proyecto educativo personal. DataHub es open-source bajo Apache License 2.0.

---

## 👤 Autor

**Agustin** — Platform Engineering lab como proyecto de aprendizaje

**Stack:** DataHub, Docker, AWS (EC2, CloudFormation), MySQL, OpenSearch, Kafka, Prometheus, Grafana, Bash, Python

---

## 🚧 Próximos Pasos

- [ ] Migrar a Kubernetes con Helm charts
- [ ] CI/CD con GitHub Actions
- [ ] Alertas automáticas vía Slack
- [ ] Multi-environment (dev/staging/prod)
- [ ] Terraform como alternativa a CloudFormation
