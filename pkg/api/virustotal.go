package api

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/GopeedLab/gopeed/pkg/download"
	restmodel "github.com/GopeedLab/gopeed/pkg/rest/model"
	"github.com/GopeedLab/gopeed/pkg/virustotal"
)

type virusTotalScanRequest struct {
	// Upload must only be true after the user explicitly confirmed
	// sharing the file with VirusTotal.
	Upload bool `json:"upload"`
}

// virusTotalErrorResponse maps scan errors to stable messages the UI
// can show as-is. The API key never appears in them.
func virusTotalErrorResponse(err error) *Response {
	switch {
	case errors.Is(err, virustotal.ErrNoAPIKey):
		return newStatusResponse(http.StatusBadRequest,
			restmodel.NewErrorResult("virustotal api key is not configured"))
	case errors.Is(err, virustotal.ErrRateLimited):
		return newStatusResponse(http.StatusTooManyRequests,
			restmodel.NewErrorResult("virustotal rate limit exceeded"))
	case errors.Is(err, virustotal.ErrUnauthorized):
		return newStatusResponse(http.StatusUnauthorized,
			restmodel.NewErrorResult("virustotal api key was rejected"))
	case errors.Is(err, download.ErrTaskNotFound):
		return taskNotFoundResponse()
	default:
		return newErrorResponse(err.Error())
	}
}

func (s *Service) scanTaskVirusTotal(ctx *Context) *Response {
	taskID := ctx.PathParam("id")
	if taskID == "" {
		return invalidIDResponse()
	}
	var request virusTotalScanRequest
	if len(ctx.Body) > 0 {
		if response := decodeRequest(ctx.Body, &request); response != nil {
			return response
		}
	}
	// Uploading waits for the analysis, so allow more time than a lookup.
	timeout := 2 * time.Minute
	if request.Upload {
		timeout = 15 * time.Minute
	}
	scanCtx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	report, err := s.Downloader.ScanTaskVirusTotal(scanCtx, taskID, request.Upload)
	if err != nil {
		return virusTotalErrorResponse(err)
	}
	return newOKResponse(report)
}

func (s *Service) scanExtensionVirusTotal(ctx *Context) *Response {
	identity := ctx.PathParam("identity")
	if identity == "" {
		return newErrorResponse("param invalid: identity", restmodel.CodeInvalidParam)
	}
	var request virusTotalScanRequest
	if len(ctx.Body) > 0 {
		if response := decodeRequest(ctx.Body, &request); response != nil {
			return response
		}
	}
	timeout := 2 * time.Minute
	if request.Upload {
		timeout = 15 * time.Minute
	}
	scanCtx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	result, err := s.Downloader.ScanExtensionVirusTotal(scanCtx, identity, request.Upload)
	if err != nil {
		return virusTotalErrorResponse(err)
	}
	return newOKResponse(result)
}
