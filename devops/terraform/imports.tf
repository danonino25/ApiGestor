# Adopta (importa) recursos que ya existian, sin recrearlos.
# Solo actua cuando las variables de importacion estan definidas; en una
# cuenta nueva quedan vacias y Terraform crea todo desde cero.

import {
  for_each = var.import_existing_mysql ? toset(["db"]) : toset([])
  to       = aiven_mysql.db
  id       = "${var.aiven_project}/${var.mysql_service_name}"
}

import {
  for_each = var.render_backend_service_id != "" ? toset(["backend"]) : toset([])
  to       = render_web_service.backend
  id       = var.render_backend_service_id
}

import {
  for_each = var.render_frontend_service_id != "" ? toset(["frontend"]) : toset([])
  to       = render_web_service.frontend
  id       = var.render_frontend_service_id
}
