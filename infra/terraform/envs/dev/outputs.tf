output "inbox_bucket"       { value = module.s3.inbox_bucket_name }
output "outbox_bucket"      { value = module.s3.outbox_bucket_name }
output "table_name"         { value = module.dynamodb.table_name }
output "topic_arn"          { value = module.sns.topic_arn }
output "state_machine_arn"  { value = module.stepfunctions.state_machine_arn }
