#!/usr/bin/env bash
set -euo pipefail

TF_DIR="infra/terraform/envs/dev"

INBOX=$(cd "$TF_DIR" && terraform output -raw inbox_bucket)
OUTBOX=$(cd "$TF_DIR" && terraform output -raw outbox_bucket)
TABLE=$(cd "$TF_DIR" && terraform output -raw table_name)
SM_ARN=$(cd "$TF_DIR" && terraform output -raw state_machine_arn)

TENANT="tenant1"
DOCID="doc-$(date +%s)"
KEY="${TENANT}/${DOCID}.pdf"

echo "Uploading sample to s3://${INBOX}/${KEY}"
awslocal s3 cp samples/sample.pdf "s3://${INBOX}/${KEY}"

echo "Waiting for StepFunctions execution..."
./scripts/wait_execution.sh "$SM_ARN" 90 >/tmp/exec.json

echo "Checking outbox JSON: s3://${OUTBOX}/${TENANT}/${DOCID}.json"
awslocal s3 ls "s3://${OUTBOX}/${TENANT}/${DOCID}.json"
awslocal s3 cp "s3://${OUTBOX}/${TENANT}/${DOCID}.json" /tmp/outbox.json
cat /tmp/outbox.json | head -c 400; echo

echo "Checking DynamoDB item..."
PK="DOC#${DOCID}"
SK="TENANT#${TENANT}"

awslocal dynamodb get-item \
  --table-name "$TABLE" \
  --key "{\"PK\":{\"S\":\"$PK\"},\"SK\":{\"S\":\"$SK\"}}" \
  --output json | head -c 600; echo

echo "OK smoke test."
