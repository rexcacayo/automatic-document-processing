locals {
  definition_raw = var.definition_json
  definition = replace(
    replace(
      replace(
        replace(local.definition_raw,
          "__LAMBDA_NORMALIZE__", var.lambda_normalize_arn),
        "__LAMBDA_EXTRACT__", var.lambda_extract_arn),
      "__LAMBDA_VALIDATE__", var.lambda_validate_arn),
    "__LAMBDA_PERSIST__", var.lambda_persist_arn)
}


resource "aws_sfn_state_machine" "sm" {
  name       = var.name
  role_arn   = var.role_arn
  definition = local.definition
  type       = "STANDARD"
}


