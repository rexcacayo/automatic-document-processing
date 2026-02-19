package model

type Extracted struct {
	Title    string   `json:"title,omitempty"`
	Summary  string   `json:"summary,omitempty"`
	Keywords []string `json:"keywords,omitempty"`
	Entities []string `json:"entities,omitempty"` // genérico para MVP
}

type Validation struct {
	Ok       bool     `json:"ok"`
	Errors   []string `json:"errors,omitempty"`
	Warnings []string `json:"warnings,omitempty"`
}

type DocError struct {
	Code    string `json:"code"`
	Message string `json:"message"`
	Where   string `json:"where,omitempty"`
}

type DocumentContext struct {
	Tenant string `json:"tenant"`
	DocID  string `json:"docId"`
	Bucket string `json:"bucket"`
	Key    string `json:"key"`

	Stage  string `json:"stage,omitempty"`  // NORMALIZED|EXTRACTED|VALIDATED|PERSISTED|FAILED
	Status string `json:"status,omitempty"` // OK|FAILED

	IngestedAt string `json:"ingestedAt,omitempty"`
	UpdatedAt  string `json:"updatedAt,omitempty"`

	Extracted  *Extracted  `json:"extracted,omitempty"`
	Validation *Validation `json:"validation,omitempty"`
	OutboxKey  string      `json:"outbox_key,omitempty"`
	Errors     []DocError  `json:"errors,omitempty"`
}
