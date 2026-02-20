# Automatic Document Processing Pipeline (POC)

## Overview

This project is a **Serverless document ingestion and processing
pipeline** built on AWS architecture principles and designed using a
*LocalStack-first development strategy*.

The goal of the POC is to demonstrate an end-to-end automated workflow
that:

1.  Receives a document (PDF) in an S3 bucket
2.  Triggers an event-driven orchestration
3.  Extracts structured information from the document
4.  Validates and persists the results
5.  Publishes a notification event

The pipeline is fully reproducible using **Terraform**, **Go Lambdas**,
and **Step Functions**, and runs locally using **LocalStack** while
remaining compatible with real AWS.

------------------------------------------------------------------------

## Architecture

### High Level Flow

            ┌──────────────┐
            │   Upload PDF │
            │   (S3 Inbox) │
            └──────┬───────┘
                   │ ObjectCreated
                   ▼
            ┌──────────────┐
            │ EventBridge  │
            └──────┬───────┘
                   ▼
            ┌────────────────────┐
            │ Step Functions     │
            │  Orchestration     │
            └──────┬─────────────┘
                   │
         ┌─────────┼───────────┬────────────┐
         ▼         ▼           ▼            ▼
     Normalize   Extract     Validate   Persist+Notify
      Lambda      Lambda      Lambda        Lambda
                                             │
                        ┌────────────────────┼─────────────────────┐
                        ▼                    ▼                     ▼
                    DynamoDB            S3 Outbox              SNS Topic
                   (documents)        (structured JSON)       (doc-events)

------------------------------------------------------------------------

## Components

### S3 Buckets

  Bucket          Purpose
  --------------- -------------------------------
  `docs-inbox`    Receives uploaded documents
  `docs-outbox`   Stores structured JSON result

### EventBridge

Receives `ObjectCreated` events from S3 and starts the Step Functions
execution.

> In LocalStack this event is simulated because S3 → EventBridge native
> integration is not always emitted.

### Step Functions

State machine orchestrating the document processing pipeline:

    Normalize → Extract → Validate → PersistNotify

It also contains failure handling logic to persist FAILED executions.

### Lambda Functions

  -----------------------------------------------------------------------
  Lambda                              Responsibility
  ----------------------------------- -----------------------------------
  normalize                           Converts raw S3 event into
                                      canonical DocumentContext

  extract                             Extracts structured data from the
                                      document (simulated / future
                                      Bedrock)

  validate                            Applies business validation rules

  persist_notify                      Stores result and publishes event
  -----------------------------------------------------------------------

### DynamoDB

Table: `documents`

Primary key:

    PK = DOC#{docId}
    SK = TENANT#{tenant}

Stores document processing status and metadata.

### SNS

Topic: `doc-events`

Publishes processing result notifications.

------------------------------------------------------------------------

## Document Contract

The pipeline revolves around a stable JSON contract called
**DocumentContext**.

``` json
{
  "tenant": "tenant1",
  "docId": "doc-123",
  "bucket": "docs-inbox",
  "key": "tenant1/doc-123.pdf",
  "stage": "PERSISTED",
  "status": "OK",
  "ingestedAt": "RFC3339",
  "updatedAt": "RFC3339",
  "extracted": {
    "title": "string",
    "summary": "string",
    "keywords": ["string"],
    "entities": ["string"]
  },
  "validation": { "ok": true },
  "outbox_key": "tenant1/doc-123.json",
  "errors": []
}
```

**Important:**\
This contract MUST NOT be broken.\
Future AI integrations (Bedrock/OpenAI) must produce data compatible
with this structure.

------------------------------------------------------------------------

## Local Development (LocalStack)

### Requirements

-   Docker
-   Terraform
-   Go 1.26+
-   Python (for awslocal)

Install awslocal:

``` bash
pip install awscli-local
```

Start LocalStack:

``` bash
docker compose up -d
```

### First Run

``` bash
make tf-init
make deploy
```

### Run End-to-End Test

``` bash
make test-local
```

This will:

1.  Upload a PDF
2.  Simulate S3 event
3.  Execute Step Functions
4.  Verify S3 outbox
5.  Verify DynamoDB

Expected output:

    Smoke test passed successfully

------------------------------------------------------------------------

## AWS Real Environment

When deployed to AWS:

-   Remove event simulation
-   EventBridge will be triggered natively by S3

Run:

``` bash
make test-aws
```

------------------------------------------------------------------------

## Configuration Flags

  Variable                    Description
  --------------------------- -----------------------------------
  `SIMULATE_S3_EVENTBRIDGE`   Enables local S3 event simulation
  `ENDPOINT_URL`              LocalStack endpoint
  `REGION`                    AWS region
  `TENANT`                    Test tenant
  `DOCID`                     Test document id

------------------------------------------------------------------------

## Extract Provider (Future)

The system is designed to support pluggable extractors:

    EXTRACT_PROVIDER=local | bedrock

  Provider   Behavior
  ---------- ------------------------------------
  local      simulated extraction
  bedrock    AI extraction using Amazon Bedrock

------------------------------------------------------------------------

## Why LocalStack?

LocalStack allows:

-   Fast development
-   Offline testing
-   Infrastructure validation
-   Terraform reproducibility

The architecture remains compatible with AWS real.

------------------------------------------------------------------------

## Known Limitations

-   S3 → EventBridge is simulated locally
-   Extractor currently mocked
-   No OCR yet (Textract future)

------------------------------------------------------------------------

## Future Work

-   Integrate Amazon Bedrock for real document understanding
-   Add OCR (Textract)
-   Add observability (CloudWatch metrics & tracing)
-   Add idempotency safeguards
-   Add multi-tenant authorization

------------------------------------------------------------------------

## POC Status

**POC Completed**

The system successfully demonstrates:

✔ Event-driven orchestration\
✔ Serverless processing\
✔ Structured data extraction pipeline\
✔ Persistence and notifications\
✔ Local and cloud parity

------------------------------------------------------------------------

## Author
Ricardo Lugaresi
Automatic Document Processing Pipeline -- Serverless AWS Architecture
POC
