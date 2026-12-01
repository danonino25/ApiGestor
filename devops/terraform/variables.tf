# ---------------------------- Aiven (BD) ----------------------------
variable "aiven_project" {
  description = "Nombre del proyecto en Aiven (Console -> Projects)"
  type        = string
}

variable "mysql_service_name" {
  description = "Nombre del servicio MySQL en Aiven"
  type        = string
}

variable "aiven_cloud" {
  description = "Region/nube donde vive la BD (ej. do-nyc, aws-us-east-1)"
  type        = string
}

variable "aiven_plan" {
  description = "Plan de Aiven. El gratuito se ve en Console -> Service -> Plan"
  type        = string
  default     = "free-1-5gb"
}

variable "mysql_database" {
  description = "Base de datos que usa la aplicacion"
  type        = string
  default     = "defaultdb"
}

# ---------------------------- Render (apps) ----------------------------
variable "render_region" {
  description = "Region de Render para ambos servicios"
  type        = string
  default     = "oregon"
}

variable "render_plan" {
  description = "Plan de Render (free = capa gratuita)"
  type        = string
  default     = "free"
}

variable "backend_service_name" {
  type    = string
  default = "apigestor"
}

variable "frontend_service_name" {
  type    = string
  default = "gestor-cliente"
}

variable "backend_repo_url" {
  type    = string
  default = "https://github.com/danonino25/ApiGestor"
}

variable "frontend_repo_url" {
  type    = string
  default = "https://github.com/danonino25/Gestor-Cliente"
}

variable "git_branch" {
  type    = string
  default = "main"
}

variable "auto_deploy" {
  description = <<-EOT
    false = Render NO despliega solo con cada push; el despliegue lo dispara
    Jenkins al final del pipeline, solo si pasaron pruebas, calidad y SAST.
  EOT
  type        = bool
  default     = false
}

# ------------- Importacion de recursos que ya existen (opcional) -------------
variable "render_backend_service_id" {
  description = "ID srv-... del Backend ya creado (vacio = crear uno nuevo)"
  type        = string
  default     = ""
}

variable "render_frontend_service_id" {
  description = "ID srv-... del Frontend ya creado (vacio = crear uno nuevo)"
  type        = string
  default     = ""
}

variable "import_existing_mysql" {
  description = "true = adoptar el servicio MySQL que ya existe en Aiven"
  type        = bool
  default     = false
}
