output "lambda_function_name" {
  description = "Nombre de la Lambda que procesa cambios de alarmas."
  value       = aws_lambda_function.alarm_handler.function_name
}

output "lambda_log_group_name" {
  description = "Grupo de CloudWatch Logs de la Lambda."
  value       = aws_cloudwatch_log_group.lambda.name
}

output "event_rule_name" {
  description = "Regla EventBridge que recibe cambios de alarmas."
  value       = aws_cloudwatch_event_rule.alarm_state_change.name
}

output "alarm_names" {
  description = "Alarmas que alimentan el componente serverless."
  value = [
    aws_cloudwatch_metric_alarm.alb_5xx.alarm_name,
    aws_cloudwatch_metric_alarm.ecs_cpu.alarm_name,
  ]
}
