terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region                      = var.region
  access_key                  = var.use_localstack ? "test" : null
  secret_key                  = var.use_localstack ? "test" : null
  s3_use_path_style           = var.use_localstack
  skip_credentials_validation = var.use_localstack
  skip_metadata_api_check     = var.use_localstack
  skip_requesting_account_id  = var.use_localstack

  dynamic "endpoints" {
    for_each = var.use_localstack ? [1] : []
    content {
      s3         = var.endpoint_url
      dynamodb   = var.endpoint_url
      sns        = var.endpoint_url
      iam        = var.endpoint_url
      sts        = var.endpoint_url
      logs       = var.endpoint_url
      events     = var.endpoint_url
      sfn        = var.endpoint_url
      lambda     = var.endpoint_url
    }
  }

  default_tags { tags = var.tags }
}

locals {
  inbox_bucket  = "docs-inbox"
  outbox_bucket = "docs-outbox"
  table_name    = "documents"
  topic_name    = "doc-events"
  sm_name       = "doc-pipeline"
}

module "s3" {
  source       = "../../modules/s3"
  inbox_bucket = local.inbox_bucket
  outbox_bucket= local.outbox_bucket
}

module "dynamodb" {
  source     = "../../modules/dynamodb"
  table_name = local.table_name
}

module "sns" {
  source     = "../../modules/sns"
  topic_name = local.topic_name
}

module "iam" {
  source          = "../../modules/iam"
  inbox_bucket_arn  = module.s3.inbox_bucket_arn
  outbox_bucket_arn = module.s3.outbox_bucket_arn
  table_arn         = module.dynamodb.table_arn
  topic_arn         = module.sns.topic_arn
}

# Lambdas (4)
module "lambda_normalize" {
  source        = "../../modules/lambda"
  function_name = "normalize"
  role_arn      = module.iam.lambda_role_arn
  zip_path      = "${path.module}/../../../../dist/normalize.zip"
  handler       = "bootstrap"
  runtime       = "provided.al2023"
  env = {
    AWS_REGION       = var.region
    AWS_ENDPOINT_URL = var.use_localstack ? var.lambda_endpoint_url : ""
    INBOX_BUCKET     = local.inbox_bucket
    OUTBOX_BUCKET    = local.outbox_bucket
    TABLE_NAME       = local.table_name
    TOPIC_ARN        = module.sns.topic_arn
  }
}

module "lambda_extract" {
  source        = "../../modules/lambda"
  function_name = "extract"
  role_arn      = module.iam.lambda_role_arn
  zip_path      = "${path.module}/../../../../dist/extract.zip"
  handler       = "bootstrap"
  runtime       = "provided.al2023"
  env = {
    AWS_REGION       = var.region
    AWS_ENDPOINT_URL = var.use_localstack ? var.lambda_endpoint_url : ""
  }
}

module "lambda_validate" {
  source        = "../../modules/lambda"
  function_name = "validate"
  role_arn      = module.iam.lambda_role_arn
  zip_path      = "${path.module}/../../../../dist/validate.zip"
  handler       = "bootstrap"
  runtime       = "provided.al2023"
  env = {
    AWS_REGION       = var.region
    AWS_ENDPOINT_URL = var.use_localstack ? var.lambda_endpoint_url : ""
  }
}

module "lambda_persist_notify" {
  source        = "../../modules/lambda"
  function_name = "persist_notify"
  role_arn      = module.iam.lambda_role_arn
  zip_path      = "${path.module}/../../../../dist/persist_notify.zip"
  handler       = "bootstrap"
  runtime       = "provided.al2023"
  env = {
    AWS_REGION       = var.region
    AWS_ENDPOINT_URL = var.use_localstack ? var.lambda_endpoint_url : ""
    OUTBOX_BUCKET    = local.outbox_bucket
    TABLE_NAME       = local.table_name
    TOPIC_ARN        = module.sns.topic_arn
  }
}

module "stepfunctions" {
  source     = "../../modules/stepfunctions"
  name       = local.sm_name
  role_arn   = module.iam.sfn_role_arn
  definition_json = file("${path.module}/../../statemachine/pipeline.asl.json")
  lambda_normalize_arn = module.lambda_normalize.arn
  lambda_extract_arn   = module.lambda_extract.arn
  lambda_validate_arn  = module.lambda_validate.arn
  lambda_persist_arn   = module.lambda_persist_notify.arn
}


module "eventbridge" {
  source             = "../../modules/eventbridge"
  rule_name          = "s3-objectcreated-to-sfn"
  state_machine_arn  = module.stepfunctions.state_machine_arn
  event_role_arn     = module.iam.eventbridge_to_sfn_role_arn
  inbox_bucket_name  = local.inbox_bucket
}

