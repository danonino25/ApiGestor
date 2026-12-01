# Base de datos MySQL 8 administrada en Aiven (SSL obligatorio).
resource "aiven_mysql" "db" {
  project      = var.aiven_project
  service_name = var.mysql_service_name
  cloud_name   = var.aiven_cloud
  plan         = var.aiven_plan

  # Proteccion: Terraform se niega a borrar la BD por accidente
  lifecycle {
    prevent_destroy = true
  }
}

locals {
  # Cadena JDBC construida con los datos que devuelve Aiven
  jdbc_url = format(
    "jdbc:mysql://%s:%d/%s?sslMode=REQUIRED",
    aiven_mysql.db.service_host,
    aiven_mysql.db.service_port,
    var.mysql_database,
  )
}
