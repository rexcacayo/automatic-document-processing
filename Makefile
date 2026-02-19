# --- Global Configuration ---
SHELL       := /bin/bash
DIST        := dist
SAMPLES_DIR := samples
RUN_ENV     := .run.env
FUNCS       := normalize extract validate persist_notify

# Simulate S3->EventBridge in LocalStack (LocalStack often doesn't emit S3 events to EventBridge)
SIMULATE_S3_EVENTBRIDGE ?= true

# --- Go Configuration ---
GOOS        ?= linux
GOARCH      ?= amd64
CGO_ENABLED ?= 0
LDFLAGS     := -s -w

# --- AWS / Localstack Configuration ---
REGION       ?= eu-west-1
ENDPOINT_URL ?= http://127.0.0.1:4566
AWS          ?= aws
AWSLOCAL     := $(shell command -v awslocal 2>/dev/null)
AWSCMD       := $(if $(AWSLOCAL),awslocal,$(AWS) --endpoint-url=$(ENDPOINT_URL))

# --- Terraform Configuration ---
TF_DIR ?= infra/terraform/envs/dev

# --- Test Data ---
TENANT ?= tenant1
DOCID  ?= doc-$(shell date +%s)
SAMPLE ?= $(SAMPLES_DIR)/sample.pdf

TIMEOUT ?= 120

.PHONY: help init build package tf-init deploy destroy outputs clean logs check \
        prepare-run upload put-event maybe-put-event wait-exec verify test \
        test-local test-aws status

## help: Show this help message
help:
	@echo "Usage: make [target]"
	@sed -n 's/^##//p' $(MAKEFILE_LIST) | column -t -s ':' | sed -e 's/^/ /'

# --- Development & Build ---

## init: Initialize Go module and tidy dependencies
init:
	@echo "==> Initializing Go project..."
	@if [ ! -f go.mod ]; then go mod init automatic-doc-processing-pipeline; fi
	@go mod tidy

## build: Compile all Lambda functions
build:
	@echo "==> Building binaries (GOOS=$(GOOS) GOARCH=$(GOARCH))..."
	@mkdir -p $(DIST)
	@for f in $(FUNCS); do \
		echo "  -> Building $$f"; \
		mkdir -p $(DIST)/$$f; \
		GOOS=$(GOOS) GOARCH=$(GOARCH) CGO_ENABLED=$(CGO_ENABLED) \
			go build -trimpath -ldflags="$(LDFLAGS)" -o $(DIST)/$$f/bootstrap ./cmd/$$f; \
	done

## package: Build and zip Lambdas for deployment
package: build
	@echo "==> Packaging Lambdas..."
	@for f in $(FUNCS); do \
		(cd $(DIST)/$$f && zip -q -r ../$$f.zip bootstrap); \
	done
	@ls -lh $(DIST)/*.zip

# --- Infrastructure (Terraform) ---

## tf-init: Initialize Terraform
tf-init:
	@cd $(TF_DIR) && terraform init

## deploy: Package and apply infrastructure (Localstack or AWS)
deploy: package
	@echo "==> Deploying infrastructure..."
	@cd $(TF_DIR) && terraform apply -auto-approve

## destroy: Destroy infrastructure
destroy:
	@cd $(TF_DIR) && terraform destroy -auto-approve

## outputs: Show Terraform outputs
outputs:
	@cd $(TF_DIR) && terraform output

# --- Operations & Utilities ---

## check: List resources in Localstack/AWS to verify state
check:
	@echo "==> Checking resources via $(AWSCMD)"
	@$(AWSCMD) s3 ls || true
	@$(AWSCMD) dynamodb list-tables || true
	@$(AWSCMD) stepfunctions list-state-machines || true
	@$(AWSCMD) events list-rules || true

## status: List last executions for the state machine
status:
	@SM_ARN=$$(cd $(TF_DIR) && terraform output -raw state_machine_arn); \
	$(AWSCMD) stepfunctions list-executions --state-machine-arn "$$SM_ARN" --max-results 5

# --- Internal Helpers ---

prepare-run:
	@echo "TENANT=$(TENANT)" > $(RUN_ENV)
	@echo "DOCID=$(DOCID)" >> $(RUN_ENV)

# --- Upload / Trigger ---

## upload: Upload a sample PDF to the inbox bucket
upload: prepare-run
	@set -e; \
	source $(RUN_ENV); \
	echo "==> Uploading: s3://docs-inbox/$$TENANT/$$DOCID.pdf"; \
	$(AWSCMD) s3 cp $(SAMPLE) s3://docs-inbox/$$TENANT/$$DOCID.pdf

## put-event: Manually trigger the S3 event in EventBridge (LocalStack workaround)
put-event: prepare-run
	@set -e; \
	source $(RUN_ENV); \
	KEY="$$TENANT/$$DOCID.pdf"; \
	$(AWSCMD) events put-events --entries "[{ \
		\"Source\":\"aws.s3\", \
		\"DetailType\":\"Object Created (Put)\", \
		\"Detail\":\"{\\\"bucket\\\":{\\\"name\\\":\\\"docs-inbox\\\"},\\\"object\\\":{\\\"key\\\":\\\"$$KEY\\\"}}\" \
	}]" > /dev/null; \
	echo "==> EventBridge event sent for $$KEY"

maybe-put-event: prepare-run
	@if [ "$(SIMULATE_S3_EVENTBRIDGE)" = "true" ]; then \
		$(MAKE) put-event; \
	else \
		echo "==> SIMULATE_S3_EVENTBRIDGE=false (skipping put-event, expecting real trigger)"; \
	fi

# --- Step Functions Wait / Verify ---

## wait-exec: Poll StepFunctions until the execution finishes
wait-exec:
	@echo "==> Waiting for StepFunctions (timeout=$(TIMEOUT)s)..."
	@set -e; \
	SM_ARN=$$(cd $(TF_DIR) && terraform output -raw state_machine_arn); \
	start=$$(date +%s); \
	while true; do \
		now=$$(date +%s); \
		if [ $$((now-start)) -gt $(TIMEOUT) ]; then echo "Timeout!"; exit 1; fi; \
		EXEC_ARN=$$($(AWSCMD) stepfunctions list-executions --state-machine-arn "$$SM_ARN" --max-results 1 --query 'executions[0].executionArn' --output text); \
		if [ "$$EXEC_ARN" = "None" ] || [ -z "$$EXEC_ARN" ]; then sleep 2; continue; fi; \
		STATUS=$$($(AWSCMD) stepfunctions describe-execution --execution-arn "$$EXEC_ARN" --query 'status' --output text); \
		echo "  -> Execution: $$STATUS"; \
		if [[ "$$STATUS" =~ ^(SUCCEEDED|FAILED|TIMED_OUT|ABORTED)$$ ]]; then \
			$(AWSCMD) stepfunctions describe-execution --execution-arn "$$EXEC_ARN" --output json > /tmp/last_exec.json; \
			break; \
		fi; \
		sleep 2; \
	done

## verify: Check S3 Outbox and DynamoDB for expected results
verify: prepare-run
	@set -e; \
	source $(RUN_ENV); \
	OUTBOX=$$(cd $(TF_DIR) && terraform output -raw outbox_bucket); \
	TABLE=$$(cd $(TF_DIR) && terraform output -raw table_name); \
	echo "==> Verifying S3 Outbox..."; \
	$(AWSCMD) s3 ls s3://$$OUTBOX/$$TENANT/$$DOCID.json; \
	echo "==> Verifying DynamoDB..."; \
	$(AWSCMD) dynamodb get-item --table-name "$$TABLE" --key "{\"PK\":{\"S\":\"DOC#$$DOCID\"},\"SK\":{\"S\":\"TENANT#$$TENANT\"}}"

# --- Tests ---

## test: Run a full end-to-end smoke test (uses SIMULATE_S3_EVENTBRIDGE flag)
test: upload maybe-put-event wait-exec verify
	@echo "==> Smoke test passed successfully."

## test-local: Deploy + run test with LocalStack workaround enabled
test-local: deploy
	@$(MAKE) SIMULATE_S3_EVENTBRIDGE=true test

## test-aws: Deploy + run test expecting real S3->EventBridge trigger (AWS real)
test-aws: deploy
	@$(MAKE) SIMULATE_S3_EVENTBRIDGE=false test

# --- Logs ---

## logs: Show the last execution details
logs:
	@if [ -f /tmp/last_exec.json ]; then cat /tmp/last_exec.json; else echo "No logs found. Run wait-exec first."; fi

# --- Cleanup ---

clean:
	@echo "==> Cleaning workspace..."
	@rm -rf $(DIST) $(RUN_ENV) /tmp/last_exec.json /tmp/outbox.json
