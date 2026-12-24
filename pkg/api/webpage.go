package api

import (
	"errors"
	"net/http"

	"github.com/GopeedLab/gopeed/pkg/download"
	restmodel "github.com/GopeedLab/gopeed/pkg/rest/model"
)

// Site download ("save page as") endpoints, shared by the Flutter UI
// and the native macOS UI:
//
//	POST /api/v1/webpage
//	  {url, dir?, name?, mode?, exclude?, sameDomainOnly?,
//	   maxResources?, maxResourceBytes?, maxTotalBytes?, concurrency?}
//	  -> {id}
//	GET  /api/v1/webpage/{id}
//	  -> {id, url, status, dir, file?, total, completed,
//	      failed: [{url, reason}], error?}
//
// dir defaults to the configured download directory. mode is "full"
// (default: HTML plus referenced resources) or "html" (HTML only).
// exclude lists resource categories to skip: "images", "styles",
// "scripts", "fonts", "media", "frames", "other". sameDomainOnly
// skips resources whose host differs from the page host (subdomains
// count as external). Limits default to maxResources 200,
// maxResourceBytes 33554432, maxTotalBytes 268435456 and concurrency
// 8, clamped to hard caps of 1000 / 1 GiB / 4 GiB / 2..32; resources
// are always downloaded in parallel. name overrides the site name in
// the zip file name, which is otherwise taken from og:site_name, the
// application-name meta, the title, then the host name:
// "<site>_Full_save.zip" or "<site>_HTML_only.zip" inside dir, with a
// numbered variant when taken (existing files are never overwritten).
// The zip contains index.html (references rewritten to relative
// paths; skipped or failed resources keep absolute URLs) plus
// assets/. The job runs in the background; poll the GET endpoint
// until status is "done" or "error". total can grow while
// stylesheets are parsed; completed counts saved resources and failed
// lists the rest with reasons, so completed+len(failed) out of total
// is the overall progress. dir is the requested directory while
// running and the created zip path once done; file holds the same zip
// path. Jobs are kept in memory only and are lost on restart.
// Responses use the usual {code, msg, data} envelope.

func (s *Service) createWebpageJob(ctx *Context) *Response {
	var request download.WebpageRequest
	if response := decodeRequest(ctx.Body, &request); response != nil {
		return response
	}
	id, err := s.Downloader.StartWebpageDownload(&request)
	if err != nil {
		return newErrorResponse(err.Error(), restmodel.CodeInvalidParam)
	}
	return newOKResponse(map[string]any{"id": id})
}

func (s *Service) getWebpageJob(ctx *Context) *Response {
	id := ctx.PathParam("id")
	if id == "" {
		return invalidIDResponse()
	}
	job, err := s.Downloader.GetWebpageJob(id)
	if err != nil {
		if errors.Is(err, download.ErrWebpageJobNotFound) {
			return newStatusResponse(http.StatusNotFound, restmodel.NewErrorResult("webpage job not found", restmodel.CodeTaskNotFound))
		}
		return newErrorResponse(err.Error())
	}
	return newOKResponse(job)
}
