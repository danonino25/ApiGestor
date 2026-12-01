# Token aleatorio que protege /actuator/prometheus en ambos servicios.
# Prometheus lo usa para leer las metricas (ver devops/README.md).
resource "random_password" "metrics_token" {
  length  = 40
  special = false
}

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

  # Configuracion inyectada como variables de entorno (12-Factor App).
  # Los valores sensibles salen de Aiven; no se escriben en el codigo.
  env_vars = {
    DATABASE_URL  = { value = local.jdbc_url }
    DB_USERNAME   = { value = aiven_mysql.db.service_username }
    DB_PASSWORD   = { value = aiven_mysql.db.service_password }
    DB_POOL_SIZE  = { value = "5" }
    METRICS_TOKEN = { value = random_password.metrics_token.result }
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
    API_URL       = { value = render_web_service.backend.url }
    METRICS_TOKEN = { value = random_password.metrics_token.result }
  }
}
