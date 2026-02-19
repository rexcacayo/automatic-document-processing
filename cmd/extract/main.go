package main

import (
	"context"
	"strings"
	"time"

	"automatic-doc-processing-pipeline/internal/model"

	"github.com/aws/aws-lambda-go/lambda"
)

func now() string { return time.Now().UTC().Format(time.RFC3339) }

func handler(ctx context.Context, dc model.DocumentContext) (model.DocumentContext, error) {
	// MVP: extracción fake basada en key/docId
	title := "Document " + dc.DocID
	if strings.Contains(strings.ToLower(dc.Key), "invoice") {
		title = "Document " + dc.DocID + " (looks like invoice-ish)"
	}

	dc.Extracted = &model.Extracted{
		Title:    title,
		Summary:  "Auto-generated summary (local simulation).",
		Keywords: []string{"document", "mvp", dc.Tenant},
		Entities: []string{dc.DocID},
	}
	dc.Stage = "EXTRACTED"
	dc.UpdatedAt = now()
	return dc, nil
}

func main() { lambda.Start(handler) }
