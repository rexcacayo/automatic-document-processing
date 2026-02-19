variable "name"            { type = string }
variable "role_arn"        { type = string }
variable "definition_json" { type = string }

# lambda arns para interpolar en ASL template si quieres; aquí lo resolvemos sustituyendo tokens.
variable "lambda_normalize_arn" { type = string }
variable "lambda_extract_arn"   { type = string }
variable "lambda_validate_arn"  { type = string }
variable "lambda_persist_arn"   { type = string }