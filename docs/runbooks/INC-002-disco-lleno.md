# INC-002: Disco Lleno Impide Arranque de DataHub

**Severidad:** Alta  
**Categoría:** Infraestructura / Storage  
**Fecha:** 2026-07-27  
**Estado:** Resuelto

---

## Síntomas

Al intentar ejecutar `datahub docker quickstart`:

```
Total Docker disk space available 9.84GB is below the minimum threshold 13GB.
You can increase the disk space allocated to Docker in the Docker settings or free up disk space
```

El CLI aborta antes de arrancar los contenedores.

---

## Causa Raíz

La instancia EC2 se creó con un volumen EBS de **30 GB**, pero durante la instalación manual:

1. `apt-get upgrade -y` descargó actualizaciones (~5 GB)
2. Imágenes Docker de DataHub (~14 GB)
3. Dos versiones de imágenes (v1.5 y v1.6) por CLI downgrade/upgrade
4. Contenedores con logs acumulados (~2.5 GB)

**Total usado:** ~20 GB de 30 GB → Solo 9.84 GB libres.

DataHub requiere mínimo 13 GB libres para operar con seguridad.

---

## Diagnóstico

### Paso 1: Verificar espacio en disco

```bash
df -h /
```

**Resultado:**
```
Filesystem      Size  Used Avail Use% Mounted on
/dev/root        29G   16G   13G  56% /
```

Solo 13 GB libres, pero Docker reporta 9.84 GB disponibles.

### Paso 2: Verificar uso de Docker

```bash
docker system df
```

**Resultado:**
```
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          9         8         14.34GB   13.01MB (0%)
Containers      8         6         2.553GB   40.74MB (1%)
Local Volumes   4         4         1.74GB    0B (0%)
Build Cache     0         0         0B        0B
```

14.34 GB en imágenes, con 3.27 GB recuperables eliminando las inactivas.

---

## Solución Inmediata

### Paso 1: Limpiar imágenes no utilizadas

```bash
docker image prune -a -f
```

**Resultado:** Liberó 3.27 GB.

### Paso 2: Verificar espacio recuperado

```bash
df -h /
```

**Resultado:**
```
Filesystem      Size  Used Avail Use% Mounted on
/dev/root        29G   16G   13G  56% /
```

Ahora 13 GB libres — justo en el límite.

---

## Solución Permanente

Ampliar el volumen EBS de 30 GB a 40 GB.

### Paso 1: Modificar el volumen EBS

Desde la máquina local (AWS CLI):

```bash
# Obtener el Volume ID
VOLUME_ID=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=datahub-lab" \
  --query 'Reservations[0].Instances[0].BlockDeviceMappings[0].Ebs.VolumeId' \
  --output text)

# Ampliar a 40 GB
aws ec2 modify-volume --volume-id $VOLUME_ID --size 40
```

**Nota:** El volumen puede estar en estado `optimizing` si ya fue modificado antes. Esperar a que complete o proceder igual — el tamaño ya se aplicó.

### Paso 2: Extender la partición y filesystem (en la EC2)

```bash
# Extender la partición
sudo growpart /dev/nvme0n1 1

# Extender el filesystem
sudo resize2fs /dev/nvme0n1p1

# Verificar
df -h /
```

**Resultado:**
```
Filesystem      Size  Used Avail Use% Mounted on
/dev/root        39G   17G   23G  42% /
```

23 GB libres — suficiente para operar DataHub con margen.

---

## Prevención

### En CloudFormation

Configurar volumen EBS de 40 GB desde el inicio:

```yaml
BlockDeviceMappings:
  - DeviceName: /dev/sda1
    Ebs:
      VolumeSize: 40  # Mínimo 40 GB para DataHub
      VolumeType: gp3
```

### Monitoreo proactivo

Configurar alarma de CloudWatch para espacio en disco:

```yaml
DiskSpaceAlarm:
  Type: AWS::CloudWatch::Alarm
  Properties:
    AlarmName: datahub-disk-space-low
    MetricName: disk_used_percent
    Namespace: CWAgent
    Threshold: 80
    ComparisonOperator: GreaterThanThreshold
    EvaluationPeriods: 2
    AlarmActions:
      - !Ref SNSTopic
```

### Script de limpieza periódico

Ejecutar `cleanup.sh` semanalmente con cron:

```bash
0 3 * * 0 /home/ubuntu/scripts/cleanup.sh >> /var/log/datahub-cleanup.log 2>&1
```

---

## Lecciones Aprendidas

1. **Dimensionar disco con margen del 50%** — si DataHub ocupa 20 GB, usar 40 GB, no 30 GB
2. **Eliminar `apt-get upgrade -y` del UserData** — solo usar `apt-get update` para reducir tiempo y espacio
3. **Pin de versiones de imágenes** — evitar que el CLI descargue múltiples versiones
4. **Monitoreo de disco desde el día 1** — no esperar a que falle

---

## Referencias

- [AWS EBS Volume Modification](https://docs.aws.amazon.com/ebs/latest/userguide/requesting-ebs-volume-modifications.html)
- [Linux Filesystem Extension](https://docs.aws.amazon.com/ebs/latest/userguide/recognize-expanded-volume-linux.html)
- [Docker System Pruning](https://docs.docker.com/config/pruning/)
