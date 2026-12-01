# Componente serverless de observabilidad.
#
# CloudWatch Alarm -> EventBridge -> Lambda -> CloudWatch Logs.
# La Lambda no mantiene servidores: se ejecuta solo cuando una alarma cambia
# de estado. Usa LabRole porque AWS Academy no permite crear roles IAM propios.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.7"
    }
  }
}

locals {
  name_prefix = "${var.project}-${var.environment}"
}

data "archive_file" "lambda" {
  type        = "zip"
  source_dir  = "${path.module}/lambda"
  output_path = "${path.module}/.terraform/${local.name_prefix}-alarm-handler.zip"
}

# AWS Academy no permite crear claves KMS propias; AWS cifra los logs con su clave administrada.
# nosemgrep: terraform.aws.security.aws-cloudwatch-log-group-unencrypted.aws-cloudwatch-log-group-unencrypted
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.name_prefix}-alarm-handler"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-alarm-handler"
  })
}

resource "aws_lambda_function" "alarm_handler" {
  function_name    = "${local.name_prefix}-alarm-handler"
  description      = "Registra cambios de alarmas de CloudWatch para Tero"
  role             = var.lambda_role_arn
  runtime          = "python3.12"
  handler          = "index.lambda_handler"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout          = 10
  memory_size      = 128

  tracing_config {
    mode = "Active"
  }

  # Solo contiene el nombre del ambiente, no credenciales ni valores sensibles.
  # AWS Academy no permite crear claves KMS propias; AWS cifra el entorno con su clave administrada.
  # nosemgrep: terraform.aws.security.aws-lambda-environment-unencrypted.aws-lambda-environment-unencrypted
  environment {
    variables = {
      ENVIRONMENT = var.environment
    }
  }

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-alarm-handler"
  })
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  alarm_name          = "${local.name_prefix}-alb-5xx"
  alarm_description   = "El ALB público devuelve demasiadas respuestas 5xx"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_ELB_5XX_Count"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 5
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.load_balancer_arn_suffix
  }

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-alb-5xx"
  })
}

resource "aws_cloudwatch_metric_alarm" "ecs_cpu" {
  alarm_name          = "${local.name_prefix}-${var.ecs_service_name}-cpu"
  alarm_description   = "El servicio ECS supera 80% de CPU"
  namespace           = "ECS/ContainerInsights"
  metric_name         = "CpuUtilized"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 3
  threshold           = 80
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-${var.ecs_service_name}-cpu"
  })
}

resource "aws_cloudwatch_event_rule" "alarm_state_change" {
  name        = "${local.name_prefix}-alarm-state-change"
  description = "Envía alarmas de Tero en estado ALARM a Lambda"

  event_pattern = jsonencode({
    source      = ["aws.cloudwatch"]
    detail-type = ["CloudWatch Alarm State Change"]
    detail = {
      state = {
        value = ["ALARM"]
      }
      alarmName = [
        aws_cloudwatch_metric_alarm.alb_5xx.alarm_name,
        aws_cloudwatch_metric_alarm.ecs_cpu.alarm_name,
      ]
    }
  })

  tags = merge(var.tags, {
    Name = "${local.name_prefix}-alarm-state-change"
  })
}

resource "aws_cloudwatch_event_target" "lambda" {
  rule = aws_cloudwatch_event_rule.alarm_state_change.name
  arn  = aws_lambda_function.alarm_handler.arn
}

resource "aws_lambda_permission" "eventbridge" {
  statement_id  = "AllowEventBridgeAlarmEvents"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.alarm_handler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.alarm_state_change.arn
}
