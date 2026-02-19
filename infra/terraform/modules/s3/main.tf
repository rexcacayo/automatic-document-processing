resource "aws_s3_bucket" "inbox"  { bucket = var.inbox_bucket }
resource "aws_s3_bucket" "outbox" { bucket = var.outbox_bucket }


