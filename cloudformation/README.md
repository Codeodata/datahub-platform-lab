# CloudFormation — Automatización del DataHub Lab

Este template replica toda la infraestructura que creaste manualmente en la Fase 9, pero de forma reproducible y versionada.

---

## Qué crea el template

| Recurso | Descripción |
|---------|-------------|
| Security Group | Puertos 22 (SSH), 9002 (Frontend), 8080 (GMS API) |
| EC2 t3.xlarge | Ubuntu 22.04 LTS con 40 GB EBS gp3 |
| UserData script | Instala Docker, Docker Compose y DataHub CLI automáticamente |

**El stack NO levanta DataHub automáticamente** — solo prepara la instancia. Tenés que conectarte por SSH y ejecutar `./start-datahub.sh`.

---

## Crear el stack

```bash
aws cloudformation create-stack \
  --stack-name datahub-lab \
  --template-body file://cloudformation/datahub-lab.yaml \
  --parameters \
    ParameterKey=KeyPairName,ParameterValue=datahub-lab \
    ParameterKey=InstanceType,ParameterValue=t3.xlarge \
    ParameterKey=VolumeSize,ParameterValue=40 \
  --region us-east-1
```

### Esperar a que complete

```bash
aws cloudformation wait stack-create-complete --stack-name datahub-lab
```

Esto tarda ~3-5 minutos.

---

## Ver los outputs (IP pública, SSH command, URLs)

```bash
aws cloudformation describe-stacks \
  --stack-name datahub-lab \
  --query 'Stacks[0].Outputs' \
  --output table
```

---

## Conectarse y verificar DataHub

```bash
# Obtener la IP pública del stack
PUBLIC_IP=$(aws cloudformation describe-stacks \
  --stack-name datahub-lab \
  --query 'Stacks[0].Outputs[?OutputKey==`PublicIP`].OutputValue' \
  --output text)

# Conectarse
ssh -i ~/.ssh/datahub-lab.pem ubuntu@$PUBLIC_IP

# Verificar que DataHub está arrancando
tail -f /var/log/datahub-autostart.log

# Verificar el servicio systemd
sudo systemctl status datahub-autostart.service

# Ver contenedores corriendo (esperar ~10-15 min después del boot)
docker ps
```

**DataHub arranca automáticamente al crear el stack.** Esperá 10-15 minutos después del `CREATE_COMPLETE` y accedé a `http://<PUBLIC_IP>:9002`.

---

## Comportamiento del auto-start

- **Primera vez (create-stack):** DataHub arranca inmediatamente en background
- **Reinicio (stop → start):** El servicio systemd lo arranca automáticamente al boot
- **Logs:** `/var/log/datahub-autostart.log`
- **Control manual:** `./start-datahub.sh` o `datahub docker quickstart --stop`

---

## Actualizar el stack (cambiar tamaño de instancia, disco, etc.)

```bash
aws cloudformation update-stack \
  --stack-name datahub-lab \
  --template-body file://cloudformation/datahub-lab.yaml \
  --parameters \
    ParameterKey=InstanceType,ParameterValue=t3.large \
    ParameterKey=VolumeSize,ParameterValue=50
```

---

## Eliminar el stack (destruir toda la infraestructura)

```bash
aws cloudformation delete-stack --stack-name datahub-lab
```

Esto elimina:
- EC2 instance
- Security Group
- **EBS volume se conserva** (`DeleteOnTermination: false`) — hay que borrarlo manualmente si querés

---

## Ver eventos del stack en tiempo real

```bash
aws cloudformation describe-stack-events \
  --stack-name datahub-lab \
  --query 'StackEvents[0:10].[Timestamp,ResourceStatus,ResourceType,LogicalResourceId]' \
  --output table
```

---

## Parámetros configurables

| Parámetro | Default | Descripción |
|-----------|---------|-------------|
| `KeyPairName` | `datahub-lab` | Key Pair para SSH |
| `InstanceType` | `t3.xlarge` | Tipo de instancia (t3.large, t3.xlarge, t3.2xlarge) |
| `VolumeSize` | `40` | Tamaño del disco en GB (mínimo 30) |
| `SSHAllowedCIDR` | `0.0.0.0/0` | CIDR permitido para SSH (cambiar a tu IP en prod) |

---

## Validar el template antes de crear

```bash
aws cloudformation validate-template \
  --template-body file://cloudformation/datahub-lab.yaml
```

---

## Costos

CloudFormation es **gratuito**. Solo pagás por los recursos creados:

| Recurso | Costo |
|---------|-------|
| EC2 t3.xlarge | ~$0.17/hora mientras esté running |
| EBS 40 GB gp3 | ~$3.20/mes |
| Security Group | $0 |

**Total:** ~$0.17/hora + $3.20/mes (storage). Apagar la instancia deja de cobrar cómputo.

---

## Diferencias con el despliegue manual

| Manual (Fase 9) | CloudFormation |
|---|---|
| Ejecutaste comandos AWS CLI uno por uno | Un solo comando `create-stack` |
| SG ID, Instance ID quedaron en tu terminal | Guardados en los Outputs del stack |
| UserData no configurado | UserData instala Docker y CLI automáticamente |
| IP cambia al reiniciar | IP cambia (igual), pero podés agregar Elastic IP al template |
| Documentación separada | El template ES la documentación |

---

## Próximos pasos

1. **Crear el stack** con el comando de arriba
2. **Conectarse y arrancar DataHub**
3. **Comparar** el tiempo vs el despliegue manual
4. **Destruir el stack** cuando termines de probar

El template ya está listo para usar. Solo necesitás tener el key pair `datahub-lab` creado (ya lo tenés).
