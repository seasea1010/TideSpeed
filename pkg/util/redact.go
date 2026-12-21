package util

import (
	"net/url"
	"regexp"
	"strings"
)

// RedactSecrets removes credentials and other secrets from free-form text
// that is about to be written to a log. It is deliberately conservative:
// URL query strings are dropped wholesale (signed download URLs carry
// their credentials there), URL userinfo is masked, and well-known
// secret-bearing keys (token, password, cookie, authorization, ...) have
// their values masked wherever they appear as key=value, key: value or
// "key":"value" pairs. Ordinary log text without those shapes is
// returned unchanged.
func RedactSecrets(text string) string {
	if text == "" {
		return text
	}
	text = redactURLUserinfo(text)
	text = redactURLQuery(text)
	text = redactSecretHeaders(text)
	text = redactSecretPairs(text)
	text = redactBearerTokens(text)
	return text
}

// RedactURL returns a log-safe form of a single URL: scheme and host
// only. Paths are dropped too, because some URLs carry their secret in
// the path (webhook endpoints are the classic example). A value that
// does not parse as a URL with a host is masked completely.
func RedactURL(raw string) string {
	parsed, err := url.Parse(strings.TrimSpace(raw))
	if err != nil || parsed.Host == "" {
		return "***"
	}
	if parsed.Scheme == "" {
		return parsed.Host + "/***"
	}
	return parsed.Scheme + "://" + parsed.Host + "/***"
}

var (
	// scheme://userinfo@host -> scheme://***@host
	urlUserinfoPattern = regexp.MustCompile(`([a-zA-Z][a-zA-Z0-9+.-]*://)[^/\s"'@]+@`)
	// scheme://host/path?query -> scheme://host/path?*** ; the query runs
	// until whitespace or a quote/bracket that cannot be part of it.
	urlQueryPattern = regexp.MustCompile(`([a-zA-Z][a-zA-Z0-9+.-]*://[^\s"'<>]*?)\?[^\s"'<>]*`)
	// magnet:?xt=... and other opaque URIs with a query part.
	opaqueQueryPattern = regexp.MustCompile(`\b(magnet|ed2k):\?[^\s"'<>]*`)
	// /some/path?query as it appears in a request line or an error.
	pathQueryPattern = regexp.MustCompile(`(/[A-Za-z0-9._~%/-]*)\?[^\s"'<>]*`)
	// Cookie / Authorization headers: the value runs to the end of the
	// line (or the closing quote in JSON), because it contains spaces
	// and semicolons that pair-style masking would stop at.
	secretHeaderPattern = regexp.MustCompile(`(?i)((?:set-)?cookie|authorization)(\s*:\s*)(?:"[^"]*"|[^\r\n"]+)`)
	// key=value / key: value / "key":"value" for secret-bearing keys.
	secretPairPattern = regexp.MustCompile(`(?i)(["']?(?:x-apikey|api[-_]?key|access[-_]?token|refresh[-_]?token|auth[-_]?token|x-api-token|token|password|passwd|pwd|secret|cookie|set-cookie|authorization|session[-_]?id|private[-_]?key)["']?\s*[:=]\s*)(?:"[^"]*"|'[^']*'|[^\s,;&"']+)`)
	// Authorization: Bearer <token> that was not caught above because the
	// value contains a space.
	bearerPattern = regexp.MustCompile(`(?i)\b(bearer\s+)[A-Za-z0-9._~+/=-]+`)
)

func redactURLUserinfo(text string) string {
	return urlUserinfoPattern.ReplaceAllString(text, "${1}***@")
}

func redactURLQuery(text string) string {
	text = urlQueryPattern.ReplaceAllString(text, "${1}?***")
	text = opaqueQueryPattern.ReplaceAllString(text, "${1}:?***")
	return pathQueryPattern.ReplaceAllString(text, "${1}?***")
}

func redactSecretHeaders(text string) string {
	return secretHeaderPattern.ReplaceAllString(text, "${1}${2}***")
}

func redactSecretPairs(text string) string {
	return secretPairPattern.ReplaceAllString(text, "${1}***")
}

func redactBearerTokens(text string) string {
	return bearerPattern.ReplaceAllString(text, "${1}***")
}
