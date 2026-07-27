# INC-006: Diálogo Interactivo Durante `apt-get upgrade` en UserData

**Severidad:** Media  
**Categoría:** Automatización / Linux  
**Fecha:** 2026-07-27  
**Estado:** Resuelto

---

## Síntomas

Durante la ejecución manual de `apt-get upgrade -y` en la instancia EC2, el proceso se detiene mostrando un diálogo interactivo:

```
┌──────────────────────────┤ Daemons using outdated libraries ├───────────────────────────┐
│                                                                                           │
│ Which services should be restarted?                                                     │
│                                                                                           │
│    [ ] cron.service                                                                      │
│    [ ] dbus.service                                                                      │
│    [ ] multipathd.service                                                                │
│    [ ] networkd-dispatcher.service                                                       │
│    [ ] packagekit.service                                                                │
│    [ ] polkit.service                                                                    │
│    [ ] rsyslog.service                                                                   │
│    [ ] ssh.service                                                                       │
│    [ ] systemd-journald.service                                                          │
│    [ ] systemd-logind.service                                                            │
│    [ ] systemd-networkd.service                                                          │
│    [ ] systemd-resolved.service                                                          │
│    [ ] systemd-timedated.service                                                         │
│    [ ] systemd-udevd.service                                                             │
│    [ ] udisks2.service                                                                   │
│    [ ] unattended-upgrades.service                                                       │
│                                                                                           │
│                                   <Ok>                      <Cancel>                     │
│                                                                                           │
└───────────────────────────────────────────────────────────────────────────────────────────┘
```

El proceso espera input del usuario y **no puede continuar** automáticamente.

---

## Causa Raíz

Ubuntu 22.04+ incluye el paquete `needrestart` que:

1. Detecta servicios usando librerías desactualizadas después de un `apt upgrade`
2. Muestra un diálogo interactivo (via `debconf`) pidiendo al usuario seleccionar qué servicios reiniciar
3. Si corre en un script automatizado (UserData, CI/CD), el script **se bloquea esperando input**

Este comportamiento es útil en administración manual pero problemático en automatización.

---

## Diagnóstico

### Paso 1: Identificar el paquete responsable

```bash
dpkg -l | grep needrestart
```

**Resultado:**
```
ii  needrestart  3.5-5ubuntu2  all  check which daemons need to be restarted after library upgrades
```

El paquete `needrestart` está instalado.

### Paso 2: Verificar configuración actual

```bash
cat /etc/needrestart/needrestart.conf | grep -E "^\$nrconf"
```

**Default:**
```perl
$nrconf{restart} = 'i';  # 'i' = interactive mode
```

Modo interactivo habilitado.

---

## Solución

### Opción A: Deshabilitar needrestart temporalmente (para UserData manual)

```bash
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a  # 'a' = automatic, no prompt
apt-get upgrade -y
```

### Opción B: Configurar needrestart permanentemente (para AMIs custom)

```bash
# Cambiar modo a automático
sudo sed -i "s/^#\$nrconf{restart} = 'i';/\$nrconf{restart} = 'a';/" /etc/needrestart/needrestart.conf
```

O crear un archivo de configuración:

```bash
cat > /etc/needrestart/conf.d/50-auto.conf << 'EOF'
# Restart services automatically without prompting
$nrconf{restart} = 'a';
EOF
```

### Opción C: Remover needrestart (si no se necesita)

```bash
sudo apt-get remove -y needrestart
```

**Nota:** Esto elimina la funcionalidad de detectar servicios desactualizados.

### Opción D: Usar `DEBIAN_FRONTEND=noninteractive` globalmente en UserData

En el UserData de CloudFormation:

```bash
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get upgrade -y
apt-get install -y docker-ce docker-ce-cli containerd.io
```

Esto evita **todos** los diálogos de debconf, no solo needrestart.

---

## Solución Aplicada en CloudFormation

Template actualizado para evitar el diálogo:

```yaml
UserData:
  Fn::Base64: !Sub |
    #!/bin/bash
    set -e
    
    # Prevenir diálogos interactivos
    export DEBIAN_FRONTEND=noninteractive
    export NEEDRESTART_MODE=a
    
    # Update sin upgrade (más rápido y sin diálogos)
    apt-get update
    
    # Si necesitás upgrade, usar con las variables de arriba
    # apt-get upgrade -y
    
    # Instalar Docker
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
```

**Resultado:** No más bloqueos por diálogos interactivos.

---

## Prevención

### 1. Usar DEBIAN_FRONTEND=noninteractive en todos los scripts automatizados

```bash
#!/bin/bash
export DEBIAN_FRONTEND=noninteractive
# ... resto del script
```

### 2. Configurar needrestart en AMIs base

Si creás AMIs custom, configurar needrestart antes de crear la imagen:

```bash
# Durante la preparación de la AMI
echo '$nrconf{restart} = "a";' | sudo tee /etc/needrestart/conf.d/50-auto.conf
```

### 3. Evitar `apt-get upgrade` en UserData

El `upgrade` es lento y propenso a problemas interactivos. En un lab o desarrollo:

```bash
# Solo update, sin upgrade
apt-get update
apt-get install -y <paquetes-específicos>
```

En producción, usar AMIs actualizadas regularmente (ej: cada mes).

### 4. Testing de UserData en instancias limpias

Antes de deployar un template a producción, probarlo en una AMI limpia:

```bash
# Crear instancia de prueba
aws ec2 run-instances \
  --image-id ami-0c7217cdde317cfec \
  --instance-type t3.micro \
  --user-data file://test-userdata.sh

# Monitorear logs
ssh ubuntu@<IP> sudo tail -f /var/log/cloud-init-output.log
```

---

## Otros Diálogos Comunes en `apt-get upgrade`

### 1. Kernel upgrade (GRUB configuration)

```
Configuring grub-pc
┌─────────────────────────┐
│ Grub install devices:   │
│ [*] /dev/sda            │
│                         │
│        <Ok>             │
└─────────────────────────┘
```

**Solución:**
```bash
export DEBIAN_FRONTEND=noninteractive
```

### 2. Configuration file changes

```
Configuration file '/etc/ssh/sshd_config'
 ==> Modified (by you or by a script) since installation.
 ==> Package distributor has shipped an updated version.
   What would you like to do about it ?
```

**Solución:**
```bash
# Mantener versión local sin preguntar
apt-get -o Dpkg::Options::="--force-confold" upgrade -y
```

### 3. Service restart prompts (systemd)

```
A new version of /lib/systemd/systemd is available.
Do you want to restart?
```

**Solución:** Combinación de `DEBIAN_FRONTEND` y `NEEDRESTART_MODE`.

---

## Comandos de Troubleshooting

```bash
# Ver estado de needrestart
dpkg -l | grep needrestart

# Ver configuración actual
cat /etc/needrestart/needrestart.conf | grep restart

# Ejecutar upgrade sin interacción
DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get upgrade -y

# Ver paquetes que requieren restart
sudo needrestart -l

# Ver servicios usando librerías desactualizadas
sudo needrestart -r l
```

---

## Lecciones Aprendidas

1. **Ubuntu 22.04+ es más interactivo** — needrestart es nuevo y requiere configuración explícita
2. **DEBIAN_FRONTEND debe ser global** — exportarlo al inicio del script, no por comando
3. **Testing en AMIs limpias es crítico** — lo que funciona en una instancia usada puede fallar en UserData
4. **Minimizar upgrades en automatización** — solo instalar paquetes específicos necesarios

---

## Referencias

- [needrestart Documentation](https://github.com/liske/needrestart)
- [Debian Frontend Environment](https://www.debian.org/doc/manuals/debian-faq/ch-pkgtools.en.html#s-frontends)
- [apt-get Non-Interactive Mode](https://raphaelhertzog.com/2010/09/21/debian-conffile-configuration-file-managed-by-dpkg/)
- [Cloud-init and Package Updates](https://cloudinit.readthedocs.io/en/latest/topics/examples.html#update-apt-database-and-upgrade-packages)
