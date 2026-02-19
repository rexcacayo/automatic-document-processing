resource "aws_cloudwatch_event_rule" "rule" {
  name = var.rule_name

  event_pattern = jsonencode({
    "source": ["aws.s3"],
    "detail": {
      "bucket": {
        "name": [var.inbox_bucket_name]
      }
    }
  })
}


resource "aws_cloudwatch_event_target" "to_sfn" {
  rule     = aws_cloudwatch_event_rule.rule.name
  arn      = var.state_machine_arn
  role_arn = var.event_role_arn

  # Pasamos el evento tal cual (normalize se encarga).
  input_path = "$"
}


