output "backend_url" {
  description = "URL publica del Backend"
  value       = render_web_service.backend.url
}

output "frontend_url" {
  description = "URL publica del Frontend"
  value       = render_web_service.frontend.url
}

output "backend_health" {
  value = "${render_web_service.backend.url}/actuator/health"
}

output "mysql_host" {
  description = "Host de la BD (sin credenciales)"
  value       = "${aiven_mysql.db.service_host}:${aiven_mysql.db.service_port}"
}

output "metrics_token" {
  description = "Token para que Prometheus lea /actuator/prometheus (sensible)"
  value       = random_password.metrics_token.result
  sensitive   = true
}
