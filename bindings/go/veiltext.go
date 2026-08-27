package veiltext

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"time"
)

// Client talks to a VeilText HTTP server.
type Client struct {
	BaseURL    string
	HTTPClient *http.Client
	AdminToken string
}

type Step struct {
	Type string `json:"type"`
	Key  string `json:"key,omitempty"`
}

type EncryptResponse struct {
	OK            bool   `json:"ok"`
	Ciphertext    string `json:"ciphertext"`
	PipelineDesc  string `json:"pipeline_desc"`
	PlaintextHash string `json:"plaintext_hash"`
	Error         string `json:"error"`
}

type DecryptResponse struct {
	OK        bool   `json:"ok"`
	Plaintext string `json:"plaintext"`
	Verified  *bool  `json:"verified"`
	HashMatch *bool  `json:"hash_match"`
	Error     string `json:"error"`
}

func New(baseURL string) *Client {
	if baseURL == "" {
		baseURL = "http://127.0.0.1:7478"
	}
	return &Client{
		BaseURL: baseURL,
		HTTPClient: &http.Client{
			Timeout: 30 * time.Second,
		},
	}
}

func (c *Client) Encrypt(text string, pipeline []Step) (*EncryptResponse, error) {
	var out EncryptResponse
	if err := c.post("/api/encrypt", map[string]any{"text": text, "pipeline": pipeline}, &out); err != nil {
		return nil, err
	}
	if !out.OK {
		return &out, fmt.Errorf("veiltext: %s", out.Error)
	}
	return &out, nil
}

func (c *Client) Decrypt(text string, pipeline []Step) (*DecryptResponse, error) {
	var out DecryptResponse
	if err := c.post("/api/decrypt", map[string]any{"text": text, "pipeline": pipeline}, &out); err != nil {
		return nil, err
	}
	if !out.OK {
		return &out, fmt.Errorf("veiltext: %s", out.Error)
	}
	return &out, nil
}

func (c *Client) post(path string, body any, out any) error {
	raw, err := json.Marshal(body)
	if err != nil {
		return err
	}
	req, err := http.NewRequest(http.MethodPost, c.BaseURL+path, bytes.NewReader(raw))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	if c.AdminToken != "" {
		req.Header.Set("X-Admin-Token", c.AdminToken)
	}
	resp, err := c.HTTPClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	data, err := io.ReadAll(resp.Body)
	if err != nil {
		return err
	}
	if err := json.Unmarshal(data, out); err != nil {
		return fmt.Errorf("decode response: %w; body=%s", err, string(data))
	}
	return nil
}
