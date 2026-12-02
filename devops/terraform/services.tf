# Token aleatorio que protege /actuator/prometheus en ambos servicios.
# Prometheus lo usa para leer las metricas (ver devops/README.md).
resource "random_password" "metrics_token" {
  length  = 40
  special = false
}

# ---------------------------------------------------------------------------
# Nota tecnica:
# el provider render-oss/render v1.9.1 envia siempre "maintenance_mode" al
# ACTUALIZAR un servicio y la API de Render lo rechaza en el plan gratuito
# (issue #80 del provider, correccion pendiente en el PR #105). Por eso:
#   - los servicios se declaran con los valores que ya tienen (sin diferencias,
#     Terraform no necesita actualizarlos), y
#   - la configuracion nueva vive en un Environment Group, un recurso aparte
#     que se vincula a los servicios sin modificarlos.
# ---------------------------------------------------------------------------

# ------------------------------ Backend (API) ------------------------------
resource "render_web_service" "backend" {
  name              = var.backend_service_name
  plan              = var.render_plan
  region            = var.render_region
  health_check_path = "/actuator/health"

  runtime_source = {
    docker = {
      repo_url        = var.backend_repo_url
      branch          = var.git_branch
      dockerfile_path = "./Dockerfile"
      auto_deploy     = var.auto_deploy
    }
  }

  # Conexion a la BD construida con los datos que devuelve Aiven (12-Factor App).
  env_vars = {
    DATABASE_URL = { value = local.jdbc_url }
    DB_USERNAME  = { value = aiven_mysql.db.service_username }
    DB_PASSWORD  = { value = aiven_mysql.db.service_password }
  }
}

# ----------------------------- Frontend (UI) -----------------------------
resource "render_web_service" "frontend" {
  name              = var.frontend_service_name
  plan              = var.render_plan
  region            = var.render_region
  health_check_path = "/actuator/health"

  runtime_source = {
    docker = {
      repo_url        = var.frontend_repo_url
      branch          = var.git_branch
      dockerfile_path = "./Dockerfile"
      auto_deploy     = var.auto_deploy
    }
  }

  # El Frontend apunta a la URL publica HTTPS que Render asigno al Backend
  env_vars = {
    API_URL = { value = render_web_service.backend.url }
  }
}

# ------------------- Configuracion compartida (Env Group) -------------------
resource "render_env_group" "observabilidad" {
  name = "gestor-observabilidad"

  env_vars = {
    METRICS_TOKEN = { value = random_password.metrics_token.result }
    DB_POOL_SIZE  = { value = "5" }
  }
}

resource "render_env_group_link" "observabilidad" {
  env_group_id = render_env_group.observabilidad.id
  service_ids = [
    render_web_service.backend.id,
    render_web_service.frontend.id,
  ]
}
