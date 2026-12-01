# Circuito DevOps + IaC — Gestor de Proyectos

Este directorio contiene todo lo necesario para **aprovisionar, desplegar, monitorear y
probar el rendimiento** del Gestor de Proyectos. Todo está versionado y es reproducible.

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

Las credenciales van **solo** como variables de entorno (nunca en archivos):

```powershell
$env:RENDER_API_KEY  = "<API key de Render: Account Settings > API Keys>"
$env:RENDER_OWNER_ID = "<ID del workspace de Render: tea-... o usr-...>"
$env:AIVEN_TOKEN     = "<token de Aiven: User profile > Tokens>"
cd devops\terraform
copy terraform.tfvars.example terraform.tfvars   # proyecto, servicio e IDs (no son secretos)
docker run --rm -it -v "${PWD}:/w" -w /w -e RENDER_API_KEY -e RENDER_OWNER_ID -e AIVEN_TOKEN hashicorp/terraform:1.10 init
docker run --rm -it -v "${PWD}:/w" -w /w -e RENDER_API_KEY -e RENDER_OWNER_ID -e AIVEN_TOKEN hashicorp/terraform:1.10 plan
docker run --rm -it -v "${PWD}:/w" -w /w -e RENDER_API_KEY -e RENDER_OWNER_ID -e AIVEN_TOKEN hashicorp/terraform:1.10 apply
```

- **Recursos que ya existían:** `imports.tf` los adopta sin recrearlos (`import_existing_mysql`,
  `render_backend_service_id`, `render_frontend_service_id` en `terraform.tfvars`).
- **Cuenta nueva:** deja esas variables vacías y `apply` crea BD + Backend + Frontend desde cero.
- Terraform construye la cadena JDBC con los datos de Aiven, genera el token de métricas
  y pasa la URL del Backend al Frontend: **ningún secreto se escribe en el código**.
- El estado (`terraform.tfstate`) contiene secretos y está en `.gitignore`.

Token para que Prometheus lea las métricas de la nube:

```powershell
docker run --rm -v "${PWD}:/w" -w /w hashicorp/terraform:1.10 output -raw metrics_token | Out-File -NoNewline -Encoding ascii ..\monitoring\prometheus\secrets\metrics_token
```

## 4. Prueba de carga (k6)

```powershell
cd devops
docker compose --env-file .env run --rm k6                      # perfil "carga" (20 VUs máx.)
docker compose --env-file .env run --rm -e PERFIL=estres k6     # estrés acotado (40 VUs máx.)
```

Resultados: consola, `k6/reportes/reporte-k6.html`, `k6/reportes/resumen-*.json|txt` y la
fila **Prueba de carga (k6)** del tablero de Grafana.
Solo se ejecuta contra servicios propios, con límites de usuarios y duración.
