resource "aws_lambda_function" "fn" {
  function_name = var.function_name
  role          = var.role_arn
  filename      = var.zip_path
  source_code_hash = filebase64sha256(var.zip_path)

  runtime = var.runtime
  handler = var.handler

  environment { variables = var.env }
  timeout     = 30
  memory_size = 256
}

output "arn" { value = aws_lambda_function.fn.arn }
