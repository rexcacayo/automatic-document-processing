output "inbox_bucket_name"  { value = aws_s3_bucket.inbox.bucket }
output "outbox_bucket_name" { value = aws_s3_bucket.outbox.bucket }
output "inbox_bucket_arn"   { value = aws_s3_bucket.inbox.arn }
output "outbox_bucket_arn"  { value = aws_s3_bucket.outbox.arn }