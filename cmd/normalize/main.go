package main

import (
	"context"
	"encoding/json"
	"os"
	"strings"
	"time"

	"automatic-doc-processing-pipeline/internal/model"

	"github.com/aws/aws-lambda-go/lambda"
)

type EventBridgeS3 struct {
	Detail struct {
		Bucket struct {
			Name string `json:"name"`
		} `json:"bucket"`
		Object struct {
			Key string `json:"key"`
		} `json:"object"`
	} `json:"detail"`
}

func now() string { return time.Now().UTC().Format(time.RFC3339) }

func handler(ctx context.Context, raw json.RawMessage) (model.DocumentContext, error) {
	var ev EventBridgeS3
	if err := json.Unmarshal(raw, &ev); err != nil {
		return model.DocumentContext{}, err
	}

	key := ev.Detail.Object.Key
	bucket := ev.Detail.Bucket.Name
	parts := strings.Split(key, "/")
	if len(parts) < 2 {
		return model.DocumentContext{}, &json.UnmarshalTypeError{Value: "key", Type: nil}
	}

	tenant := parts[0]
	filename := parts[len(parts)-1]
	docID := strings.TrimSuffix(filename, ".pdf")

	dc := model.DocumentContext{
		Tenant:     tenant,
		DocID:      docID,
		Bucket:     bucket,
		Key:        key,
		Stage:      "NORMALIZED",
		Status:     "OK",
		IngestedAt: now(),
		UpdatedAt:  now(),
	}

	_ = os.Getenv("AWS_REGION") // reservado; útil para logs/diagnóstico
	return dc, nil
}

func main() { lambda.Start(handler) }
