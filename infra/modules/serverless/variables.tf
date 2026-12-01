variable "project" {
  description = "Prefijo de los recursos."
  type        = string
}

variable "environment" {
  description = "Ambiente al que pertenece la solución."
  type        = string
}

variable "lambda_role_arn" {
  description = "Rol existente que puede asumir Lambda (LabRole en Academy)."
  type        = string
}

variable "load_balancer_arn_suffix" {
  description = "Sufijo del ARN del ALB público para la alarma de errores 5xx."
  type        = string
}

variable "ecs_cluster_name" {
  description = "Nombre del clúster ECS observado."
  type        = string
}

variable "ecs_service_name" {
  description = "Servicio ECS observado por la alarma de CPU."
  type        = string
  default     = "ui"
}

variable "log_retention_days" {
  description = "Días de retención de logs de la Lambda."
  type        = number
  default     = 7
}

variable "tags" {
  description = "Etiquetas adicionales."
  type        = map(string)
  default     = {}
}
