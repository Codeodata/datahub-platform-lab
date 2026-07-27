# Uso de la Plataforma DataHub — Guía Práctica

## Acceso

URL: **http://localhost:9002**
Usuario: `datahub` | Contraseña: `datahub`

---

## 1. Datasets

Un Dataset representa una tabla, vista, topic de Kafka, archivo, o cualquier fuente de datos.

### Crear un Dataset manualmente

1. Ir a **Catalog** → **Datasets**
2. Click en **+ New** (o usar el CLI)
3. Completar:
   - **Name:** `orders_raw`
   - **Platform:** `MySQL`
   - **Origin:** `PROD`
   - **Description:** "Tabla cruda de órdenes del sistema transaccional"

### Crear dataset via CLI

```bash
# Crear un archivo YAML de ingestion
cat > ingest-demo.yml << 'EOF'
source:
  type: mysql
  config:
    host_port: localhost:3306
    database: demo
    username: root
    password: root

sink:
  type: datahub-rest
  config:
    server: http://localhost:8080
EOF

datahub ingest -c ingest-demo.yml
```

### Explorar un Dataset

- Ver **Schema**: columnas, tipos, descripciones
- Ver **Lineage**: upstream/downstream
- Ver **Properties**: metadata custom
- Ver **Ownership**: propietario del dato
- Ver **Documentation**: descripción extendida

---

## 2. Usuarios

### Crear un usuario

1. Ir a **Settings** (rueda dentada, abajo a la izquierda)
2. **Users & Groups** → **Add User**
3. Completar nombre, email y rol

### Roles disponibles

| Rol         | Permisos |
|-------------|----------|
| Admin       | Todo     |
| Editor      | Leer y escribir metadatos |
| Reader      | Solo lectura |

### Crear usuario via CLI (invite)

```bash
datahub user upsert -f user.json
```

```json
{
  "id": "ana.martinez",
  "properties": {
    "displayName": "Ana Martínez",
    "email": "ana@empresa.com",
    "title": "Data Engineer"
  }
}
```

---

## 3. Metadata

### Tipos de metadata en DataHub

| Tipo               | Descripción |
|--------------------|-------------|
| Technical metadata | Schema, tipo de datos, stats, particiones |
| Business metadata  | Descripción, tags, términos de glosario |
| Operational metadata | Linaje, jobs de ingestion, pipelines |
| Social metadata    | Likes, follows, documentación colaborativa |

### Agregar descripción a un campo

1. Abrir un Dataset
2. Tab **Schema**
3. Click en el ícono de lápiz sobre una columna
4. Escribir la descripción
5. Save

### Agregar documentación (documentation tab)

En el tab **Documentation** de cualquier entidad podés escribir Markdown con contexto de negocio, SLA, contactos, links a Confluence/Jira, etc.

---

## 4. Tags

Los Tags son etiquetas libres para clasificar y buscar entidades.

### Crear y asignar un tag

1. En cualquier entidad, click en **+ Add Tag**
2. Escribir el nombre del tag (ej: `PII`, `sensitive`, `deprecated`, `gold`)
3. Confirmar → el tag se crea si no existe

### Buscar por tag

En la barra de búsqueda: `tag:PII`

### Tags recomendados para el lab

| Tag          | Uso |
|--------------|-----|
| `PII`        | Datos personales identificables |
| `sensitive`  | Datos sensibles o confidenciales |
| `deprecated` | Entidades que se van a eliminar |
| `gold`       | Fuente de verdad confiable |
| `bronze`     | Datos crudos sin procesar |
| `silver`     | Datos procesados intermedios |

---

## 5. Glossary (Glosario de Negocio)

El Glosario permite definir términos de negocio estándar y asignarlos a entidades.

### Crear un término de glosario

1. Ir a **Govern** → **Glossary**
2. Click **+ New Term**
3. Completar:
   - **Name:** `Customer Lifetime Value`
   - **Definition:** "Valor total generado por un cliente durante toda su relación con la empresa"
   - **Source:** "Finance Team"

### Crear un nodo (grupo de términos)

1. Click **+ New Node**
2. Nombre: `Finance`
3. Dentro del nodo, crear términos relacionados

### Asignar un término a un dataset

1. Abrir el dataset
2. Click **+ Add Terms**
3. Buscar el término y asignar

---

## 6. Lineage (Linaje)

El Linaje muestra el flujo de datos: de dónde vienen los datos y adónde van.

### Ver linaje de un dataset

1. Abrir cualquier dataset
2. Click en tab **Lineage**
3. Se muestra el grafo upstream/downstream

### Tipos de linaje

| Tipo         | Descripción |
|--------------|-------------|
| Upstream     | Fuentes que alimentan este dataset |
| Downstream   | Datasets que consumen este dataset |
| Column-level | Linaje a nivel de columna |

### Crear linaje manual via API GraphQL

```graphql
mutation addLineage {
  updateLineage(input: {
    edgesToAdd: [{
      downstreamUrn: "urn:li:dataset:(urn:li:dataPlatform:mysql,sales.orders_clean,PROD)"
      upstreamUrn:   "urn:li:dataset:(urn:li:dataPlatform:mysql,sales.orders_raw,PROD)"
    }]
    edgesToRemove: []
  })
}
```

Acceder al playground GraphQL en: `http://localhost:8080/api/graphql`

### Linaje via ingestion (recomendado)

La forma más habitual es que las herramientas de ingestion (dbt, Airflow, Spark) reportan el linaje automáticamente al hacer ingest.

---

## 7. Búsqueda

### Sintaxis de búsqueda

| Query                  | Resultado |
|------------------------|-----------|
| `orders`               | Entidades con "orders" en el nombre |
| `tag:PII`              | Entidades con tag PII |
| `platform:mysql`       | Solo datasets de MySQL |
| `owner:ana.martinez`   | Entidades de un propietario |
| `glossaryTerm:CLV`     | Entidades con ese término de glosario |

---

## 8. Domains (Dominios)

Los Dominios agrupan entidades bajo un dueño de datos (ej: "Finance", "Marketing", "Operations").

### Crear un dominio

1. **Govern** → **Domains** → **+ New Domain**
2. Nombre: `Finance`
3. Asignar datasets al dominio

---

## 9. Data Products

Un Data Product es una colección de datasets que representa un producto de datos publicado para consumo interno.

1. **Govern** → **Data Products** → **+ New**
2. Asociar datasets, documentar SLA, contacto y descripción

---

## Checklist de uso completado

- [ ] Crear un dataset manualmente
- [ ] Agregar descripción a columnas del schema
- [ ] Crear al menos 3 tags y asignarlos
- [ ] Crear al menos 2 términos de glosario
- [ ] Ver y explorar el linaje de un dataset
- [ ] Crear un usuario adicional
- [ ] Crear un dominio y asignar entidades
- [ ] Hacer una búsqueda con filtros
- [ ] Explorar el GraphQL Playground en `:8080/api/graphql`
