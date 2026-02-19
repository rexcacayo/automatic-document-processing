package main

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"os"
	"time"

	"github.com/aws/aws-lambda-go/lambda"

	"github.com/aws/aws-sdk-go-v2/feature/dynamodb/attributevalue"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/s3"
	s3types "github.com/aws/aws-sdk-go-v2/service/s3/types"
	"github.com/aws/aws-sdk-go-v2/service/sns"

	"automatic-doc-processing-pipeline/internal/awsx"
	"automatic-doc-processing-pipeline/internal/model"
)

type PersistInput struct {
	Mode     string                `json:"mode"` // success|failure
	Context  model.DocumentContext `json:"context"`
	SfnError any                   `json:"sfn_error,omitempty"`
}

func now() string { return time.Now().UTC().Format(time.RFC3339) }

func handler(ctx context.Context, in PersistInput) (model.DocumentContext, error) {
	region := os.Getenv("AWS_REGION")
	if region == "" {
		region = "eu-west-1"
	}

	cfg, err := awsx.Load(ctx, region)
	if err != nil {
		return model.DocumentContext{}, err
	}

	table := os.Getenv("TABLE_NAME")
	outboxBucket := os.Getenv("OUTBOX_BUCKET")
	topicArn := os.Getenv("TOPIC_ARN")

	dc := in.Context
	dc.OutboxKey = fmt.Sprintf("%s/%s.json", dc.Tenant, dc.DocID)
	dc.UpdatedAt = now()

	// Decide status final:
	if in.Mode == "failure" {
		dc.Stage = "FAILED"
		dc.Status = "FAILED"
		dc.Errors = append(dc.Errors, model.DocError{
			Code:    "SFN_FAILED",
			Message: "StepFunctions execution failed",
			Where:   "stepfunctions",
		})
	} else {
		// success path: si validation ok=false, marcamos FAILED igualmente (requisito MVP)
		if dc.Validation != nil && !dc.Validation.Ok {
			dc.Stage = "FAILED"
			dc.Status = "FAILED"
			dc.Errors = append(dc.Errors, model.DocError{
				Code:    "VALIDATION_FAILED",
				Message: "Validation failed",
				Where:   "validate",
			})
		} else {
			dc.Stage = "PERSISTED"
			dc.Status = "OK"
		}
	}

	// 1) Put outbox JSON
	s3c := awsx.NewS3(cfg)
	body, _ := json.Marshal(dc)

	_, err = s3c.PutObject(ctx, &s3.PutObjectInput{
		Bucket:      &outboxBucket,
		Key:         &dc.OutboxKey,
		Body:        bytesReader(body),
		ContentType: strPtr("application/json"),
		ACL:         s3types.ObjectCannedACLPrivate,
	})
	if err != nil {
		return dc, err
	}

	// 2) Put DynamoDB
	ddb := dynamodb.NewFromConfig(cfg)
	item := map[string]any{
		"PK":         fmt.Sprintf("DOC#%s", dc.DocID),
		"SK":         fmt.Sprintf("TENANT#%s", dc.Tenant),
		"Status":     dc.Status,
		"Stage":      dc.Stage,
		"Bucket":     dc.Bucket,
		"Key":        dc.Key,
		"OutboxKey":  dc.OutboxKey,
		"UpdatedAt":  dc.UpdatedAt,
		"IngestedAt": dc.IngestedAt,
		"Context":    string(body),
	}
	av, err := attributevalue.MarshalMap(item)
	if err != nil {
		return dc, err
	}

	_, err = ddb.PutItem(ctx, &dynamodb.PutItemInput{
		TableName: &table,
		Item:      av,
	})
	if err != nil {
		return dc, err
	}

	// 3) Publish SNS
	snsc := sns.NewFromConfig(cfg)
	msg := string(body)
	_, err = snsc.Publish(ctx, &sns.PublishInput{
		TopicArn: &topicArn,
		Message:  &msg,
	})
	if err != nil {
		return dc, err
	}

	return dc, nil
}

// helpers sin dependencias extra
func strPtr(s string) *string { return &s }

type readCloser struct{ *bytes.Reader }

func bytesReader(b []byte) *readCloser { return &readCloser{bytes.NewReader(b)} }

func main() { lambda.Start(handler) }
