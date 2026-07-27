# AWS EC2 — Despliegue Manual de DataHub

> Fase 9 del roadmap: infraestructura AWS creada manualmente antes de automatizar con Terraform.
> Región: `us-east-1` | Cuenta: `654654264662` | Usuario IAM: `terraform-eks-platform`
> **Estado: COMPLETADO ✓** — DataHub corriendo en `http://13.221.123.197:9002`

---

## Prerrequisitos

- AWS CLI instalado y configurado en WSL
- Credenciales verificadas con:

```bash
aws sts get-caller-identity
```

Output obtenido:
```json
{
    "UserId": "AIDAZQ3DPKVLN6GSVCNLM",
    "Account": "654654264662",
    "Arn": "arn:aws:iam::654654264662:user/terraform-eks-platform"
}
```

---

## Paso 1 — Key Pair para SSH ✓

```bash
aws ec2 create-key-pair \
  --key-name datahub-lab \
  --query 'KeyMaterial' \
  --output text > ~/.ssh/datahub-lab.pem

chmod 400 ~/.ssh/datahub-lab.pem
```

El archivo `.pem` queda en `~/.ssh/datahub-lab.pem`. **No compartir ni subir a Git.**

---

## Paso 2 — Security Group ✓

> **Problema encontrado:** La cuenta no tenía VPC default configurada automáticamente.
> **Solución:** Verificar el VPC ID con `describe-vpcs` y pasarlo explícitamente con `--vpc-id`.

```bash
# Verificar VPC disponible
aws ec2 describe-vpcs --query 'Vpcs[*].[VpcId,CidrBlock,IsDefault]' --output table
# Resultado: vpc-097757d134f07249e | 172.31.0.0/16 | True
```

```bash
# Crear SG especificando el VPC ID explícitamente
SG_ID=$(aws ec2 create-security-group \
  --group-name datahub-lab-sg \
  --description "DataHub Lab Security Group" \
  --vpc-id vpc-097757d134f07249e \
  --query 'GroupId' \
  --output text)

echo "Security Group: $SG_ID"

# SSH
aws ec2 authorize-security-group-ingress \
  --group-id $SG_ID --protocol tcp --port 22 --cidr 0.0.0.0/0

# DataHub Frontend
aws ec2 authorize-security-group-ingress \
  --group-id $SG_ID --protocol tcp --port 9002 --cidr 0.0.0.0/0

# DataHub GMS API
aws ec2 authorize-security-group-ingress \
  --group-id $SG_ID --protocol tcp --port 8080 --cidr 0.0.0.0/0
```

### Reglas de seguridad

| Puerto | Protocolo | Origen    | Uso               |
|--------|-----------|-----------|-------------------|
| 22     | TCP       | 0.0.0.0/0 | SSH               |
| 9002   | TCP       | 0.0.0.0/0 | DataHub Frontend  |
| 8080   | TCP       | 0.0.0.0/0 | DataHub GMS API   |

> Para producción: restringir el puerto 22 a tu IP con `$(curl -s ifconfig.me)/32`

---

## Paso 3 — EC2 (t3.xlarge, Ubuntu 22.04 LTS) ✓

```bash
AMI_ID="ami-0c7217cdde317cfec"  # Ubuntu 22.04 LTS us-east-1

INSTANCE_ID=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type t3.xlarge \
  --key-name datahub-lab \
  --security-group-ids $SG_ID \
  --block-device-mappings '[{"DeviceName":"/dev/sda1","Ebs":{"VolumeSize":30,"VolumeType":"gp3"}}]' \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=datahub-lab},{Key=Project,Value=datahub-platform-lab}]' \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "Instancia creada: $INSTANCE_ID"
```

### Specs de la instancia

| Atributo     | Valor                             |
|--------------|-----------------------------------|
| Tipo         | t3.xlarge                         |
| vCPUs        | 4                                 |
| RAM          | 16 GB                             |
| Disco        | 30 GB gp3                         |
| OS           | Ubuntu 22.04 LTS                  |
| Región       | us-east-1                         |
| Instance ID  | (guardado en variable $INSTANCE_ID) |
| Costo        | ~$0.17/hora — apagar al terminar  |

---

## Paso 4 — Obtener IP pública ✓

```bash
echo "Esperando que esté running..."
aws ec2 wait instance-running --instance-ids $INSTANCE_ID

PUBLIC_IP=$(aws ec2 describe-instances \
  --instance-ids $INSTANCE_ID \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --output text)

echo "IP pública: $PUBLIC_IP"
```

**IP obtenida:** `13.221.123.197`

> La IP pública cambia si se detiene y reinicia la instancia. Ver sección Elastic IP al final.

---

## Paso 5 — Conectarse por SSH ✓

```bash
ssh -i ~/.ssh/datahub-lab.pem ubuntu@13.221.123.197
```

Primera conexión: escribir `yes` para aceptar el fingerprint.

---

## Paso 6 — Instalar Docker ✓

```bash
sudo apt-get update && sudo apt-get upgrade -y && \
sudo apt-get install -y ca-certificates curl gnupg && \
sudo install -m 0755 -d /etc/apt/keyrings && \
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
  sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg && \
sudo chmod a+r /etc/apt/keyrings/docker.gpg && \
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null && \
sudo apt-get update && \
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin && \
sudo usermod -aG docker ubuntu && \
newgrp docker
```

> **Nota:** El `apt-get upgrade -y` puede tardar 15-20 minutos en una instancia nueva.
> Durante el proceso puede aparecer el diálogo "Daemons using outdated libraries" — presionar Enter para confirmar y continuar.

### Versiones instaladas

```
Docker Engine:  29.6.2
Docker Compose: v5.3.1
```

---

## Paso 7 — Instalar DataHub CLI ✓

Se usa un virtualenv para evitar conflictos con los paquetes del sistema en Ubuntu 22.04+:

```bash
sudo apt-get install -y python3-pip python3-venv && \
python3 -m venv ~/datahub-venv && \
source ~/datahub-venv/bin/activate && \
pip install --upgrade pip && \
pip install --upgrade acryl-datahub && \
echo 'source ~/datahub-venv/bin/activate' >> ~/.bashrc && \
datahub version
```

### Versión instalada

```
DataHub CLI version: 1.6.0.16
Python: 3.10.12
```

---

## Paso 8 — Levantar DataHub ✓

```bash
datahub docker quickstart
```

El CLI descarga el compose desde GitHub, hace pull de ~111 layers de imágenes (son layers, no contenedores) y levanta los servicios en orden.

**Tiempo total:** ~10-15 minutos la primera vez.

### Output final

```
✔ DataHub is now running
Head to http://localhost:9002 (username: datahub, password: datahub)
```

> `localhost` en ese mensaje refiere a la EC2, no a tu máquina local.
> Acceder desde el browser con la IP pública: `http://13.221.123.197:9002`

---

## Paso 9 — Verificar contenedores ✓

```bash
docker ps --format "table {{.Names}}\t{{.Status}}"
```

```
NAMES                                  STATUS
datahub-datahub-actions-quickstart-1   Up 45 seconds
datahub-datahub-gms-quickstart-1       Up About a minute (healthy)
datahub-frontend-quickstart-1          Up About a minute (healthy)
datahub-mysql-1                        Up 2 minutes (healthy)
datahub-kafka-broker-1                 Up 2 minutes (healthy)
datahub-opensearch-1                   Up 2 minutes (healthy)
```

**Acceso:** `http://13.221.123.197:9002`
**Credenciales:** `datahub` / `datahub`

---

## Gestión de la instancia

### Apagar (conserva datos, deja de cobrar por cómputo)

```bash
aws ec2 stop-instances --instance-ids <INSTANCE_ID>
```

### Prender

```bash
aws ec2 start-instances --instance-ids <INSTANCE_ID>

# Obtener nueva IP (cambia al reiniciar)
aws ec2 describe-instances \
  --instance-ids <INSTANCE_ID> \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --output text
```

### Elastic IP (IP fija, recomendado para uso continuo)

```bash
# Asignar
EIP_ALLOC=$(aws ec2 allocate-address --domain vpc --query 'AllocationId' --output text)

# Asociar
aws ec2 associate-address \
  --instance-id <INSTANCE_ID> \
  --allocation-id $EIP_ALLOC

# Ver IP fija asignada
aws ec2 describe-addresses --query 'Addresses[0].PublicIp' --output text
```

> Gratis mientras la instancia esté corriendo. Si está apagada cobra ~$0.005/hora.

---

## Destruir todo (cuando termines el lab)

```bash
# Terminar instancia
aws ec2 terminate-instances --instance-ids <INSTANCE_ID>
aws ec2 wait instance-terminated --instance-ids <INSTANCE_ID>

# Eliminar SG
aws ec2 delete-security-group --group-id <SG_ID>

# Eliminar key pair de AWS
aws ec2 delete-key-pair --key-name datahub-lab
```

---

## IDs de recursos creados

| Recurso        | ID / Valor                   |
|----------------|------------------------------|
| Key Pair       | datahub-lab                  |
| VPC            | vpc-097757d134f07249e        |
| Security Group | (guardar SG_ID del paso 2)   |
| Instance ID    | (guardar INSTANCE_ID del paso 3) |
| IP pública     | 13.221.123.197 (cambia al reiniciar) |

---

## Referencia de costos

| Recurso       | Tipo      | Costo/hora | 2h/día × 20 días |
|---------------|-----------|------------|-----------------|
| EC2           | t3.xlarge | $0.1664    | ~$6.65          |
| EBS 30GB gp3  | Storage   | $0.08/GB/mes | ~$2.40/mes    |
| Elastic IP    | (opcional)| $0.005/hr si apagada | mínimo |
