import json
import os


def lambda_handler(event, context):
    """Registra cambios de alarmas de CloudWatch como eventos operativos."""
    detail = event.get("detail", {})
    state = detail.get("state", {})
    alarm_name = detail.get("alarmName", "unknown")
    state_value = state.get("value", "UNKNOWN")

    record = {
        "event": "cloudwatch_alarm_state_change",
        "environment": os.environ.get("ENVIRONMENT", "unknown"),
        "alarm_name": alarm_name,
        "state": state_value,
        "reason": state.get("reason", ""),
        "previous_state": detail.get("previousState", {}).get("value", "UNKNOWN"),
        "timestamp": detail.get("state", {}).get("timestamp"),
        "aws_region": os.environ.get("AWS_REGION"),
    }

    # CloudWatch Logs conserva este JSON y permite filtrarlo por ambiente,
    # alarma y estado sin depender de un servidor permanente.
    print(json.dumps(record, separators=(",", ":")))

    return {"statusCode": 200, "alarm": alarm_name, "state": state_value}
