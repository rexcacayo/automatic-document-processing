output "lambda_role_arn"             { value = aws_iam_role.lambda_role.arn }
output "sfn_role_arn"                { value = aws_iam_role.sfn_role.arn }
output "eventbridge_to_sfn_role_arn" { value = aws_iam_role.eventbridge_to_sfn_role.arn }