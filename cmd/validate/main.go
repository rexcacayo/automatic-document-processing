package main

import (
	"context"
	"time"

	"automatic-doc-processing-pipeline/internal/model"

	"github.com/aws/aws-lambda-go/lambda"
)

func now() string { return time.Now().UTC().Format(time.RFC3339) }

func handler(ctx context.Context, dc model.DocumentContext) (model.DocumentContext, error) {
	errs := []string{}

	if dc.Tenant == "" {
		errs = append(errs, "tenant is required")
	}
	if dc.DocID == "" {
		errs = append(errs, "docId is required")
	}
	if dc.Bucket == "" {
		errs = append(errs, "bucket is required")
	}
	if dc.Key == "" {
		errs = append(errs, "key is required")
	}

	if dc.Extracted == nil || dc.Extracted.Title == "" {
		errs = append(errs, "extracted.title is required")
	}

	ok := len(errs) == 0
	dc.Validation = &model.Validation{Ok: ok, Errors: errs}
	dc.Stage = "VALIDATED"
	dc.Status = "OK"
	dc.UpdatedAt = now()

	// Nota: no “fallamos” aquí; dejamos que PersistNotify decida status final si ok=false.
	return dc, nil
}

func main() { lambda.Start(handler) }
