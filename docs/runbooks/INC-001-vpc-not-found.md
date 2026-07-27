# INC-001: VPC Default No Encontrada al Crear Security Group

**Severidad:** Media  
**Categoría:** Infraestructura / AWS  
**Fecha:** 2026-07-27  
**Estado:** Resuelto

---

## Síntomas

Al intentar crear un Security Group con AWS CLI:

```bash
aws ec2 create-security-group \
  --group-name datahub-lab-sg \
  --description "DataHub Lab Security Group" \
  --query 'GroupId' \
  --output text
```

**Error recibido:**
```
An error occurred (VPCIdNotSpecified) when calling the CreateSecurityGroup operation: 
No default VPC for this user
```

---

## Causa Raíz

AWS no encontró automáticamente la VPC default en la región `us-east-1`. Esto puede ocurrir cuando:

1. La cuenta nunca tuvo una VPC default
2. La VPC default fue eliminada manualmente
3. La región es diferente a la configurada en el CLI

En este caso, la VPC default **sí existía** (`vpc-097757d134f07249e`) pero AWS no la detectó automáticamente debido a la configuración de la región o las credenciales del usuario IAM.

---

## Diagnóstico

### Paso 1: Verificar VPCs disponibles

```bash
aws ec2 describe-vpcs \
  --query 'Vpcs[*].[VpcId,CidrBlock,IsDefault,Tags]' \
  --output table
```

**Resultado:**
```
------------------------------------------------------------
|                       DescribeVpcs                       |
+------------------------+-----------------+-------+-------+
|  vpc-097757d134f07249e |  172.31.0.0/16  |  True |  None |
+------------------------+-----------------+-------+-------+
```

La VPC default existe y está marcada como `IsDefault=True`.

### Paso 2: Verificar región configurada

```bash
aws configure get region
```

Confirmar que la región es `us-east-1`.

---

## Solución

Especificar explícitamente el VPC ID al crear el Security Group:

```bash
SG_ID=$(aws ec2 create-security-group \
  --group-name datahub-lab-sg \
  --description "DataHub Lab Security Group" \
  --vpc-id vpc-097757d134f07249e \
  --query 'GroupId' \
  --output text)

echo "Security Group: $SG_ID"
```

**Resultado:** Security Group creado exitosamente.

---

## Prevención

### En scripts manuales

Siempre obtener el VPC ID dinámicamente:

```bash
VPC_ID=$(aws ec2 describe-vpcs \
  --filters Name=is-default,Values=true \
  --query 'Vpcs[0].VpcId' \
  --output text)

SG_ID=$(aws ec2 create-security-group \
  --group-name my-sg \
  --description "My Security Group" \
  --vpc-id "$VPC_ID" \
  --query 'GroupId' \
  --output text)
```

### En CloudFormation

Usar el pseudo-parámetro `AWS::EC2::VPC::Id` o detectar automáticamente:

```yaml
Parameters:
  VpcId:
    Type: AWS::EC2::VPC::Id
    Description: VPC donde crear el Security Group
    Default: vpc-097757d134f07249e

Resources:
  MySecurityGroup:
    Type: AWS::EC2::SecurityGroup
    Properties:
      GroupName: my-sg
      VpcId: !Ref VpcId
```

### En Terraform

```hcl
data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "my_sg" {
  name   = "my-sg"
  vpc_id = data.aws_vpc.default.id
}
```

---

## Lecciones Aprendidas

1. **No asumir que AWS detectará recursos automáticamente** — siempre verificar y especificar explícitamente cuando sea posible
2. **Documentar VPC IDs en variables de entorno o configuración** para scripts repetidos
3. **Validar recursos antes de crear dependencias** — verificar que la VPC existe antes de crear SGs, subnets, etc.

---

## Referencias

- [AWS CLI: create-security-group](https://docs.aws.amazon.com/cli/latest/reference/ec2/create-security-group.html)
- [AWS VPC Default Documentation](https://docs.aws.amazon.com/vpc/latest/userguide/default-vpc.html)
- [Troubleshooting VPC Issues](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-troubleshooting.html)
