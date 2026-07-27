# INC-005: UserData de CloudFormation Tarda 30+ Minutos

**Severidad:** Media  
**Categoría:** Infraestructura / Automatización  
**Fecha:** 2026-07-27  
**Estado:** Resuelto

---

## Síntomas

Al crear un stack de CloudFormation con UserData que instala Docker y DataHub:

```bash
aws cloudformation create-stack \
  --stack-name datahub-lab-cfn \
  --template-body file://datahub-lab.yaml
```

El stack completa en ~5 minutos (estado `CREATE_COMPLETE`), pero al conectarse a la instancia:

```bash
ssh -i ~/.ssh/datahub-lab.pem ubuntu@<PUBLIC_IP>
docker ps
```

**Resultado:**
```
Command 'docker' not found
```

Docker no está instalado aún — el UserData todavía está ejecutándose.

Al revisar el log:

```bash
sudo tail -f /var/log/cloud-init-output.log
```

Se observa que el proceso está en `apt-get upgrade`, descargando paquetes muy lentamente.

**Tiempo total de UserData:** 30-35 minutos.

---

## Causa Raíz

El UserData incluye:

```bash
apt-get update && apt-get upgrade -y
```

El `apt-get upgrade -y`:

1. Descarga actualizaciones de **todos** los paquetes del sistema (~800-1000 paquetes en Ubuntu 22.04 nuevo)
2. Descarga ~5-7 GB de paquetes
3. Instala y configura cada paquete
4. Requiere diálogo interactivo en algunos casos (ej: "Daemons using outdated libraries")

**Tiempo del upgrade solo:** 15-20 minutos.

Luego sigue con:
- Instalación de Docker (~3 min)
- Instalación de DataHub CLI (~2 min)
- Arranque de DataHub quickstart (~10 min)

**Tiempo total:** 30-35 minutos.

---

## Diagnóstico

### Paso 1: Verificar progreso del UserData

```bash
sudo tail -f /var/log/cloud-init-output.log
```

**Observación:** Stuck en:

```
Get:10 http://security.ubuntu.com/ubuntu jammy-security/universe amd64 c-n-f Metadata [23.2 kB]
Get:11 http://security.ubuntu.com/ubuntu jammy-security/multiverse amd64 Packages [69.1 kB]
...
```

Descargando paquetes muy lentamente.

### Paso 2: Verificar en qué paso está

```bash
ps aux | grep -E "apt|docker|datahub"
```

**Resultado:** Proceso `apt-get upgrade` activo.

### Paso 3: Esperar y medir tiempo total

El UserData eventualmente completa después de 30+ minutos.

---

## Solución

### Opción A: Eliminar `apt-get upgrade` del UserData (recomendado)

El `upgrade` es innecesario para un lab — solo actualiza paquetes del sistema que no afectan Docker o DataHub.

**Antes:**
```bash
apt-get update && apt-get upgrade -y
```

**Después:**
```bash
apt-get update
```

**Resultado:** UserData completa en ~15 minutos (mitad del tiempo).

---

### Opción B: Usar AMI con Docker pre-instalado

Crear una AMI custom con Docker y DataHub CLI ya instalados. El UserData solo ejecuta `datahub docker quickstart`.

**Ventaja:** Arranque en <5 minutos.  
**Desventaja:** La AMI requiere mantenimiento (actualizaciones).

---

### Opción C: Ejecutar `datahub docker quickstart` en background desde UserData

El UserData tiene un timeout implícito. Si `datahub docker quickstart` tarda mucho, el UserData puede fallar silenciosamente.

**Solución:** Ejecutar en background y loguear a archivo:

```bash
sudo -u ubuntu bash -c '
  cd /home/ubuntu
  source datahub-venv/bin/activate
  datahub docker quickstart >> /var/log/datahub-autostart.log 2>&1
' &
```

El `&` al final ejecuta en background y el UserData completa inmediatamente.

---

### Opción D: Usar systemd service para arrancar DataHub (implementado)

Crear un servicio systemd que ejecuta DataHub al boot. El UserData instala todo pero no arranca DataHub — el servicio lo hace después.

```bash
# En el UserData
cat > /etc/systemd/system/datahub-autostart.service << 'EOF'
[Unit]
Description=DataHub Quickstart Auto-Start
After=network-online.target docker.service

[Service]
Type=oneshot
User=ubuntu
ExecStart=/home/ubuntu/start-datahub.sh
StandardOutput=append:/var/log/datahub-autostart.log
StandardError=append:/var/log/datahub-autostart.log

[Install]
WantedBy=multi-user.target
EOF

systemctl enable datahub-autostart.service
```

**Ventaja:** UserData completa rápido, DataHub arranca en paralelo después.

---

## Solución Aplicada

Combinación de **Opción A** (eliminar upgrade) y **Opción D** (systemd service):

**Template actualizado:**

```bash
# UserData (simplificado)
apt-get update  # Sin upgrade
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
# ... instalar DataHub CLI
# Crear systemd service
systemctl enable datahub-autostart.service
```

**Resultado:**
- UserData completa en ~8-10 minutos
- DataHub arranca automáticamente en background vía systemd
- Total desde `create-stack` hasta DataHub accesible: ~15-20 minutos

---

## Diálogo Interactivo Durante Upgrade

Durante `apt-get upgrade -y`, Ubuntu puede mostrar un diálogo interactivo:

```
Daemons using outdated libraries
Which services should be restarted?
[ ] service1
[ ] service2
<Ok>
```

Esto pausa el UserData esperando input del usuario (que nunca llega).

### Solución: Forzar modo no-interactivo

```bash
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y
```

Esto evita diálogos pero **no reduce el tiempo** — solo evita el bloqueo.

---

## Prevención

### 1. Minimizar operaciones en UserData

UserData debe hacer **solo lo esencial**:
- Instalar paquetes requeridos
- Configurar servicios
- Iniciar servicios críticos

Todo lo demás (actualizaciones, optimizaciones) hacerlo después del boot.

### 2. Usar AMIs optimizadas

AWS ofrece AMIs con software común pre-instalado:
- Deep Learning AMIs (con Docker y NVIDIA drivers)
- ECS-Optimized AMIs (con Docker y ECS agent)

Considerar crear una AMI custom "DataHub-ready".

### 3. Medir tiempo de UserData en desarrollo

Al modificar el UserData, medir el tiempo:

```bash
# Al inicio del UserData
echo "=== UserData started at $(date) ===" > /var/log/user-data-timing.log

# Al final
echo "=== UserData completed at $(date) ===" >> /var/log/user-data-timing.log
```

Verificar después:

```bash
cat /var/log/user-data-timing.log
```

---

## Lecciones Aprendidas

1. **`apt-get upgrade` es costoso** — solo usarlo cuando sea crítico para seguridad
2. **UserData tiene timeout** — operaciones largas (>15 min) pueden fallar
3. **Systemd services > UserData largo** — separar instalación de arranque
4. **Validar en AMI limpia** — lo que funciona en una instancia usada puede fallar en una nueva

---

## Comparación de Tiempos

| Approach | UserData | Boot → DataHub listo | Total |
|----------|----------|----------------------|-------|
| Con `apt-get upgrade` | 20 min | 10 min | 30 min |
| Sin `upgrade` | 8 min | 10 min | 18 min |
| Sin `upgrade` + systemd | 8 min | 12 min (paralelo) | 15 min |
| AMI custom | 2 min | 5 min | 7 min |

---

## Referencias

- [AWS UserData Best Practices](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/user-data.html)
- [Cloud-init Documentation](https://cloudinit.readthedocs.io/)
- [Debian Non-Interactive Mode](https://www.debian.org/doc/manuals/debian-faq/ch-pkgtools.en.html)
- [Systemd Service Units](https://www.freedesktop.org/software/systemd/man/systemd.service.html)
