# 🚀 Ejercicio5MyApiGestor - API REST Backend

API REST desarrollada en **Java 21** con **Spring Boot 3.2.5** para la administración y gestión de proyectos, tareas y asignaciones de usuarios. Incluye integración continua con **Jenkins**, análisis estático de código con **SonarQube** y generación de reportes de cobertura de código con **JaCoCo**.

---

## 🛠️ Tecnologías y Herramientas

- **Lenguaje:** Java 21 (JDK 21)
- **Framework:** Spring Boot 3.2.5
- **Persistencia:** Spring Data JPA / Hibernate
- **Base de Datos:** MariaDB / MySQL (en contenedor Docker)
- **Pruebas Unitarias e Integración:** JUnit 5, Mockito
- **Cobertura de Código:** JaCoCo Maven Plugin (Objetivo: ≥80%)
- **Calidad y Seguridad:** SonarQube Scanner Plugin (v5.5.0.6356)
- **Gestión de Dependencias:** Maven (Surefire Plugin 3.2.5)
- **CI/CD:** Jenkins LTS Pipeline

---

## 📋 Endpoints Principales

| Método | Endpoint | Descripción | Body / Parámetros |
| :--- | :--- | :--- | :--- |
| `POST` | `/addProyecto` | Registra un nuevo proyecto | Payload JSON con datos del proyecto |
| `POST` | `/buscarProyectos` | Recupera la lista de proyectos registrados | N/A |
| `POST` | `/updateProyecto` | Actualiza un proyecto existente | Payload JSON con ID y campos modificados |
| `DELETE` | `/deleteProyecto` | Elimina un proyecto de la base de datos | Payload JSON / ID |

---

## ⚙️ Configuración del Entorno y Ejecución Local

### Requisitos Previos
- **Java 21** instalado y configurado en el PATH (`java -version`).
- **Maven 3.9+** instalado.
- **Docker Desktop** activo (para la base de datos MariaDB/MySQL).

### Pasos de Ejecución

1. **Clonar el repositorio:**
   ```bash
   git clone [https://github.com/TU_USUARIO/Ejercicio5MyApiGestor.git](https://github.com/TU_USUARIO/Ejercicio5MyApiGestor.git)
   cd Ejercicio5MyApiGestor

# Circuito DevOps + IaC — Gestor de Proyectos

Este directorio contiene todo lo necesario para **aprovisionar, desplegar, monitorear y
probar el rendimiento** del Gestor de Proyectos. Todo es reproducible a partir de este repositorio.

| Carpeta | Qué contiene | Herramienta |
|---|---|---|
| `terraform/` | Infraestructura cloud: BD MySQL (Aiven) + Backend y Frontend (Render) | Terraform |
| `docker-compose.yml` | Entorno local completo: app + BD + monitoreo + logs + trazas | Docker Compose |
| `monitoring/` | Configuración de Prometheus, alertas, Alertmanager, Blackbox, Alloy y Grafana | Prometheus / Grafana |
| `k6/` | Escenarios de prueba de carga, humo y estrés | k6 |
| `db/init/` | Esquema y datos de demostración para el entorno local | MariaDB |
| `../Jenkinsfile` | Pipeline CI/CD del Backend | Jenkins |

## 1. Arquitectura

```mermaid
flowchart LR
    dev[Desarrollador] -- git push --> gh[(GitHub<br/>ApiGestor / Gestor-Cliente)]
    gh -- pollSCM --> jk[Jenkins<br/>build · pruebas · JaCoCo<br/>SonarQube · Semgrep · Docker]
    jk -- Quality Gate --> sq[SonarQube]
    jk -- Deploy Hook --> render
    tf[Terraform] -- aprovisiona --> render
    tf -- aprovisiona --> aiven
    subgraph render[Render · nube]
      web[Frontend<br/>Spring Boot + Thymeleaf<br/>Docker]
      api[Backend API<br/>Spring Boot + JPA<br/>Docker]
    end
    aiven[(Aiven<br/>MySQL 8 · SSL)]
    user[Usuario] -- HTTPS --> web
    web -- HTTPS / RestTemplate --> api
    api -- JDBC + SSL --> aiven
    subgraph mon[Monitoreo · Docker local]
      prom[Prometheus] --> am[Alertmanager]
      bb[Blackbox] --> prom
      graf[Grafana]
      loki[Loki] --> graf
      jae[Jaeger] --> graf
      prom --> graf
    end
    prom -- /actuator/prometheus<br/>Bearer token --> api
    prom -- /actuator/prometheus --> web
    bb -- sondeo HTTP --> web
    bb -- sondeo HTTP --> api
    k6[k6] -- carga controlada --> web
    k6 -- carga controlada --> api
    k6 -- remote write --> prom
```

**Retroalimentación:** Grafana y Alertmanager muestran disponibilidad, errores, latencia
y recursos. Si algo falla, la alerta lleva a los logs (Loki) y a la traza (Jaeger) del
problema; se corrige el código, se hace `git push` y el pipeline vuelve a validar y desplegar.

## 2. Entorno local completo (un comando)

Requisitos: Docker Desktop y los dos repositorios clonados lado a lado:

```
admin-proyectos/
├── Ejercicio5MyAPIGestor/   (este repo)
└── Ejercicio5Cliente/
```

```powershell
cd Ejercicio5MyAPIGestor\devops
copy .env.example .env      # y define tus contraseñas locales
mkdir monitoring\prometheus\secrets -Force; New-Item monitoring\prometheus\secrets\metrics_token -Force   # vacio hasta `tf.ps1 token`
docker compose --env-file .env up -d --build
```

| Servicio | URL |
|---|---|
| Frontend | http://localhost:8082 (usuario `demo@gestor.local` / `demo1234`) |
| Backend | http://localhost:8081/actuator/health |
| Grafana (tablero) | http://localhost:3000 (admin / la contraseña de `.env`) |
| Prometheus | http://localhost:9090 (Status → Targets, Alerts) |
| Alertmanager | http://localhost:9093 |
| Jaeger (trazas) | http://localhost:16686 |

## 3. Infraestructura en la nube con Terraform

Las credenciales van **solo** en memoria: el script `tf.ps1` las pide con entrada oculta
(o las toma de `RENDER_API_KEY`, `RENDER_OWNER_ID` y `AIVEN_TOKEN`) y ejecuta Terraform en Docker.

```powershell
cd devops\terraform
copy terraform.tfvars.example terraform.tfvars   # proyecto, servicio e IDs (no son secretos)
.\tf.ps1 init
.\tf.ps1 plan
.\tf.ps1 apply
.\tf.ps1 token          # guarda el token de metricas para Prometheus
.\render-redeploy.ps1   # Render aplica variables nuevas solo al redesplegar
```

- **Recursos que ya existían:** `imports.tf` los adopta sin recrearlos (`import_existing_mysql`,
  `render_backend_service_id`, `render_frontend_service_id` en `terraform.tfvars`).
- **Cuenta nueva:** deja esas variables vacías y `apply` crea BD + Backend + Frontend desde cero.
- Terraform construye la cadena JDBC con los datos de Aiven, genera el token de métricas
  y pasa la URL del Backend al Frontend: **ningún secreto se escribe en el código**.
- `METRICS_TOKEN` y `DB_POOL_SIZE` se definen en el Environment Group `gestor-observabilidad`,
  vinculado a ambos servicios. Render aplica los cambios de variables al redesplegar
  (`render-redeploy.ps1`).
- El auto-deploy está desactivado: Jenkins despliega con los Deploy Hooks después de pasar las pruebas.
- El estado (`terraform.tfstate`) contiene secretos y está en `.gitignore`.

## 4. Prueba de carga (k6)

```powershell
cd devops
docker compose --env-file .env run --rm k6                      # perfil "carga" (20 VUs máx.)
docker compose --env-file .env run --rm -e PERFIL=estres k6     # estrés acotado (40 VUs máx.)
```

El script muestra el resumen en consola y guarda los reportes en `k6/reportes/`
(carpeta ignorada por Git). Solo se ejecuta contra servicios propios, con límites de usuarios y duración.
