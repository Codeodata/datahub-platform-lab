# Runbooks — DataHub Platform Lab

Procedimientos de troubleshooting documentados basados en incidentes reales resueltos durante el desarrollo del lab.

---

## Runbooks Disponibles

| ID | Título | Severidad | Categoría |
|----|--------|-----------|-----------|
| [INC-001](INC-001-vpc-not-found.md) | VPC Default No Encontrada al Crear Security Group | Media | Infraestructura / AWS |
| [INC-002](INC-002-disco-lleno.md) | Disco Lleno Impide Arranque de DataHub | Alta | Infraestructura / Storage |
| [INC-003](INC-003-indices-vacios.md) | Índices de OpenSearch Vacíos Tras Ingestion | Alta | Data Pipeline / Indexing |
| [INC-004](INC-004-mae-consumer-trabado.md) | MAE Consumer Trabado — Indexación Detenida | Alta | Data Pipeline / Kafka |
| [INC-005](INC-005-userdata-lento.md) | UserData de CloudFormation Tarda 30+ Minutos | Media | Infraestructura / Automatización |
| [INC-006](INC-006-upgrade-dialogo-interactivo.md) | Diálogo Interactivo Durante apt-get upgrade | Media | Automatización / Linux |

---

## Estructura de los Runbooks

Cada runbook sigue este formato:

```markdown
# INC-XXX: Título Descriptivo

**Severidad:** Alta/Media/Baja
**Categoría:** Componente / Sistema
**Fecha:** YYYY-MM-DD
**Estado:** Resuelto/En Investigación/Conocido

## Síntomas
Descripción de lo que el usuario observa

## Causa Raíz
Explicación técnica del problema

## Diagnóstico
Pasos para confirmar el problema

## Solución
Procedimiento de resolución paso a paso

## Prevención
Cómo evitar que vuelva a ocurrir

## Lecciones Aprendidas
Conclusiones y mejores prácticas

## Referencias
Enlaces a documentación relevante
```

---

## Uso en Producción

### En incidentes activos

1. Identificar síntomas y buscar en la tabla de runbooks
2. Abrir el runbook correspondiente
3. Seguir la sección **Diagnóstico** para confirmar
4. Aplicar la **Solución** documentada
5. Implementar medidas de **Prevención**

### Al documentar incidentes nuevos

Crear un nuevo runbook siguiendo el formato estándar:

```bash
cp docs/runbooks/INC-001-vpc-not-found.md docs/runbooks/INC-007-nuevo-incidente.md
```

Actualizar:
- Título y metadata
- Síntomas observados
- Causa raíz identificada
- Pasos de diagnóstico ejecutados
- Solución aplicada
- Medidas preventivas implementadas

---

## Categorías

### Infraestructura
- AWS (VPC, EC2, EBS, networking)
- Storage (disco, volúmenes, particiones)
- Automatización (CloudFormation, Terraform, scripts)

### Data Pipeline
- Ingestion (DataHub CLI, connectors)
- Indexing (OpenSearch, MAE Consumer)
- Kafka (consumer groups, lag, rebalancing)

### Aplicación
- DataHub Frontend
- GMS (Metadata Service)
- MySQL (base de datos)
- OpenSearch (búsqueda e índices)

### Linux / Sistema Operativo
- Package management (apt, dpkg)
- Servicios (systemd, init)
- Permisos y usuarios

---

## Severidad

| Nivel | Descripción | Tiempo de respuesta |
|-------|-------------|---------------------|
| **Alta** | Servicio caído o datos inaccesibles | Inmediato |
| **Media** | Degradación de servicio o tiempo de espera largo | <2 horas |
| **Baja** | Inconveniente menor o advertencia | Próximo ciclo |

---

## Checklist Post-Incidente

Después de resolver un incidente:

- [ ] Documentar el runbook completo
- [ ] Agregar entrada en esta tabla
- [ ] Implementar medidas preventivas
- [ ] Actualizar scripts operativos si aplica
- [ ] Actualizar healthcheck.sh para detectar el problema
- [ ] Compartir lecciones aprendidas con el equipo
- [ ] Actualizar CloudFormation/Terraform si aplica

---

## Incidentes Comunes No Documentados

Problemas que no requieren runbook completo pero son útiles de conocer:

### Frontend carga pero muestra error 503
**Causa:** GMS no está healthy aún.  
**Solución:** Esperar 1-2 minutos más o `docker restart datahub-datahub-gms-quickstart-1`.

### Contenedor en estado "Restarting"
**Causa:** Falta de memoria o healthcheck fallando.  
**Diagnóstico:** `docker logs <container>` y `docker stats`.  
**Solución:** Aumentar RAM de la instancia o ajustar heap de Java.

### SSH connection refused
**Causa:** Security Group no tiene puerto 22 abierto o instancia detenida.  
**Solución:** Verificar `aws ec2 describe-instances` y SG rules.

### DataHub CLI no encontrado después de instalar
**Causa:** No está en el PATH o el venv no está activado.  
**Solución:** `source ~/datahub-venv/bin/activate` o agregar al PATH.

---

## Métricas de Incidentes

Para uso futuro en producción:

| Métrica | Valor |
|---------|-------|
| MTTR (Mean Time To Resolve) | Promedio de tiempo de resolución |
| MTBF (Mean Time Between Failures) | Tiempo promedio entre incidentes |
| Incidentes por categoría | Distribución de problemas |
| Incidentes prevenidos | Gracias a healthchecks y alertas |

---

## Referencias

- [DataHub Troubleshooting Guide](https://datahubproject.io/docs/troubleshooting/quickstart)
- [AWS Troubleshooting EC2](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-troubleshoot.html)
- [OpenSearch Troubleshooting](https://opensearch.org/docs/latest/troubleshoot/)
- [Kafka Operations Guide](https://kafka.apache.org/documentation/#operations)
