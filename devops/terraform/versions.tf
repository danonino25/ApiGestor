# Infraestructura como Codigo (IaC) del Gestor de Proyectos.
# Terraform aprovisiona y configura:
#   - Base de datos MySQL administrada en Aiven
#   - Servicio web Backend (API) en Render, construido desde su Dockerfile
#   - Servicio web Frontend en Render, construido desde su Dockerfile
# y los conecta entre si (cadena JDBC y URL de la API) sin escribir secretos.

terraform {
  required_version = ">= 1.7.0"

  required_providers {
    render = {
      source  = "render-oss/render"
      version = "~> 1.9"
    }
    aiven = {
      source  = "aiven/aiven"
      version = "~> 4.67"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# Credenciales SOLO por variables de entorno (nunca en archivos):
#   RENDER_API_KEY, RENDER_OWNER_ID  -> provider render
#   AIVEN_TOKEN                      -> provider aiven
provider "render" {
  # Espera a que termine cada despliegue para que "apply" confirme el resultado
  wait_for_deploy_completion = true
}

provider "aiven" {}
