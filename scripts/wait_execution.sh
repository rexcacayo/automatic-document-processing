#!/usr/bin/env bash
set -euo pipefail

SM_ARN="${1:?stateMachineArn required}"
TIMEOUT_SEC="${2:-60}"

start=$(date +%s)

while true; do
  now=$(date +%s)
  elapsed=$((now - start))
  if (( elapsed > TIMEOUT_SEC )); then
    echo "Timeout waiting for execution"
    exit 1
  fi

  # Última ejecución
  exec_arn=$(awslocal stepfunctions list-executions \
    --state-machine-arn "$SM_ARN" \
    --max-results 1 \
    --query 'executions[0].executionArn' \
    --output text)

  status=$(awslocal stepfunctions describe-execution \
    --execution-arn "$exec_arn" \
    --query 'status' \
    --output text)

  echo "Execution: $exec_arn status=$status"

  if [[ "$status" == "SUCCEEDED" || "$status" == "FAILED" || "$status" == "TIMED_OUT" || "$status" == "ABORTED" ]]; then
    awslocal stepfunctions describe-execution --execution-arn "$exec_arn" --output json
    exit 0
  fi

  sleep 2
done
