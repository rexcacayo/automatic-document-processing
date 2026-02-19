# S3
awslocal s3 ls
awslocal s3 ls s3://docs-inbox/
awslocal s3 ls s3://docs-outbox/ --recursive

# DynamoDB
awslocal dynamodb list-tables
awslocal dynamodb scan --table-name documents --max-items 10

# SNS
awslocal sns list-topics

# Step Functions
awslocal stepfunctions list-state-machines
awslocal stepfunctions list-executions --state-machine-arn <ARN>
awslocal stepfunctions describe-execution --execution-arn <EXEC_ARN>

# EventBridge
awslocal events list-rules
awslocal events list-targets-by-rule --rule s3-objectcreated-to-sfn

# Localstack
make tf-init
make deploy
make test-local

# AWS real
make deploy
make test-aws
