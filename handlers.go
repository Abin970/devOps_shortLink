package main

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"math/big"
	"net/http"
	"net/url"
	"time"
)

const (
	// Characters allowed in a short code: 10 digits + 26 lowercase + 26 uppercase = 62.
	shortCodeAlphabet = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
	shortCodeLength   = 7

	// Two random codes can occasionally collide. We retry with a new code this many times.
	maxCodeAttempts = 5

	maxURLLength = 2048

	// 1 << 20 means "1 shifted left 20 bits", which is 1,048,576 bytes (1 MiB).
	maxRequestBodyBytes = 1 << 20
)

// Server holds what the HTTP handlers need: a place to store links and the running version.
type Server struct {
	linkStore  LinkStore
	appVersion string
}

// NewServer builds a Server. It returns a pointer (*Server) so every handler shares the
// same Server value instead of each getting its own copy.
func NewServer(linkStore LinkStore, appVersion string) *Server {
	return &Server{linkStore: linkStore, appVersion: appVersion}
}

// Routes connects URL patterns to handler functions.
//
// A pattern looks like "METHOD /path". "{code}" is a wildcard that matches one path segment,
// and its value is read later with request.PathValue("code"). When two patterns both match,
// the more specific one wins, so "GET /healthz" beats "GET /{code}".
func (server *Server) Routes() http.Handler {
	router := http.NewServeMux()
	router.HandleFunc("POST /links", server.createLink)
	router.HandleFunc("GET /healthz", server.checkReadiness)
	router.HandleFunc("GET /livez", server.checkLiveness)
	router.HandleFunc("GET /{code}", server.redirectToDestination)

	// Wrap the router so every request gets logged.
	return logEachRequest(router)
}

// createLink handles POST /links. Expected body: {"url": "https://example.com/some/page"}.
//
// Every handler receives two things: responseWriter, used to send the reply,
// and request, which holds everything the client sent.
func (server *Server) createLink(responseWriter http.ResponseWriter, request *http.Request) {
	// Refuse to read more than 1 MiB, so one huge request can't use up memory.
	request.Body = http.MaxBytesReader(responseWriter, request.Body, maxRequestBodyBytes)

	var body createLinkRequest
	if err := json.NewDecoder(request.Body).Decode(&body); err != nil {
		writeJSON(responseWriter, http.StatusBadRequest,
			map[string]string{"error": `body must be JSON like {"url":"https://example.com"}`})
		return
	}

	if err := validateURL(body.URL); err != nil {
		writeJSON(responseWriter, http.StatusBadRequest, map[string]string{"error": err.Error()})
		return
	}

	// Two random codes can collide. The database's UNIQUE rule tells us when that happens,
	// and we simply try again with a new code.
	for attemptNumber := 1; attemptNumber <= maxCodeAttempts; attemptNumber++ {
		shortCode, err := generateShortCode(shortCodeLength)
		if err != nil {
			slog.Error("could not generate a short code", "err", err)
			writeJSON(responseWriter, http.StatusInternalServerError, map[string]string{"error": "internal error"})
			return
		}

		err = server.linkStore.SaveLink(request.Context(), shortCode, body.URL)
		if err == nil {
			writeJSON(responseWriter, http.StatusCreated, map[string]string{"code": shortCode, "url": body.URL})
			return
		}
		if !errors.Is(err, ErrDuplicateCode) {
			slog.Error("could not save link", "err", err)
			writeJSON(responseWriter, http.StatusInternalServerError, map[string]string{"error": "internal error"})
			return
		}
		// Duplicate code: loop around and try a different one.
	}

	slog.Error("ran out of attempts to find an unused short code")
	writeJSON(responseWriter, http.StatusInternalServerError, map[string]string{"error": "internal error"})
}

// createLinkRequest describes the JSON body that POST /links accepts.
// The `json:"url"` part is a struct tag: it maps the JSON key "url" to the Go field URL.
type createLinkRequest struct {
	URL string `json:"url"`
}

// redirectToDestination handles GET /{code}: answers 302 to the stored URL, or 404.
func (server *Server) redirectToDestination(responseWriter http.ResponseWriter, request *http.Request) {
	shortCode := request.PathValue("code")

	destinationURL, err := server.linkStore.FindDestinationURL(request.Context(), shortCode)
	switch {
	case errors.Is(err, ErrLinkNotFound):
		http.NotFound(responseWriter, request)
	case err != nil:
		slog.Error("could not look up link", "err", err)
		http.Error(responseWriter, "internal error", http.StatusInternalServerError)
	default:
		http.Redirect(responseWriter, request, destinationURL, http.StatusFound) // 302
	}
}

// checkReadiness handles GET /healthz. It answers 200 only if the database responds, so a
// load balancer stops sending traffic to an instance that can't reach its database.
func (server *Server) checkReadiness(responseWriter http.ResponseWriter, request *http.Request) {
	// Give the database two seconds. A hung database must not hang the health check.
	ctx, cancel := context.WithTimeout(request.Context(), 2*time.Second)
	defer cancel() // defer: run this line when the function returns, however it returns.

	if err := server.linkStore.CheckConnection(ctx); err != nil {
		slog.Warn("database check failed", "err", err)
		writeJSON(responseWriter, http.StatusServiceUnavailable,
			map[string]string{"status": "unavailable", "version": server.appVersion})
		return
	}
	writeJSON(responseWriter, http.StatusOK, map[string]string{"status": "ok", "version": server.appVersion})
}

// checkLiveness handles GET /livez. It answers 200 as long as the process runs and can
// serve a request. It deliberately ignores the database: if the database is down,
// restarting this process would not fix anything.
func (server *Server) checkLiveness(responseWriter http.ResponseWriter, request *http.Request) {
	writeJSON(responseWriter, http.StatusOK, map[string]string{"status": "alive"})
}

// validateURL returns an error describing why rawURL is not acceptable, or nil if it is fine.
// Only absolute http and https URLs are allowed, which rejects things like "javascript:...".
func validateURL(rawURL string) error {
	if rawURL == "" {
		return errors.New("url is required")
	}
	if len(rawURL) > maxURLLength {
		return fmt.Errorf("url is longer than %d characters", maxURLLength)
	}

	parsedURL, err := url.ParseRequestURI(rawURL)
	if err != nil || parsedURL.Host == "" {
		return errors.New("url must be absolute, like https://example.com/page")
	}
	if parsedURL.Scheme != "http" && parsedURL.Scheme != "https" {
		return errors.New("url scheme must be http or https")
	}
	return nil
}

// generateShortCode returns a random string of the given length using shortCodeAlphabet.
// It uses crypto/rand (unpredictable) so codes can't be guessed from earlier ones.
func generateShortCode(length int) (string, error) {
	alphabetSize := big.NewInt(int64(len(shortCodeAlphabet)))
	codeCharacters := make([]byte, length)

	for position := range codeCharacters {
		// rand.Int picks a uniformly random number from 0 up to (but not including) alphabetSize.
		randomIndex, err := rand.Int(rand.Reader, alphabetSize)
		if err != nil {
			return "", err
		}
		codeCharacters[position] = shortCodeAlphabet[randomIndex.Int64()]
	}
	return string(codeCharacters), nil
}

// writeJSON sends payload as JSON with the given HTTP status code.
// The parameter type "any" means any value is accepted here.
func writeJSON(responseWriter http.ResponseWriter, statusCode int, payload any) {
	responseWriter.Header().Set("Content-Type", "application/json")
	// Headers must be set before WriteHeader, and WriteHeader before the body.
	responseWriter.WriteHeader(statusCode)
	_ = json.NewEncoder(responseWriter).Encode(payload)
}

// statusCapturingWriter wraps a ResponseWriter so we can read the status code afterwards.
// A plain ResponseWriter lets handlers set the status but never lets you read it back.
type statusCapturingWriter struct {
	// Embedding: listing a type with no field name gives this struct all of that type's
	// methods automatically. We only override WriteHeader below.
	http.ResponseWriter
	statusCode int
}

// WriteHeader remembers the status code, then passes the call on to the real writer.
func (writer *statusCapturingWriter) WriteHeader(statusCode int) {
	writer.statusCode = statusCode
	writer.ResponseWriter.WriteHeader(statusCode)
}

// logEachRequest is "middleware": it wraps another handler and adds behaviour around it.
// It writes one log line per request to stdout with the method, path, status and duration.
func logEachRequest(nextHandler http.Handler) http.Handler {
	return http.HandlerFunc(func(responseWriter http.ResponseWriter, request *http.Request) {
		startTime := time.Now()

		// If a handler never calls WriteHeader, Go sends 200 automatically, so default to 200.
		capturingWriter := &statusCapturingWriter{ResponseWriter: responseWriter, statusCode: http.StatusOK}
		nextHandler.ServeHTTP(capturingWriter, request)

		// slog takes a message, then alternating key, value pairs.
		slog.Info("request",
			"method", request.Method,
			"path", request.URL.Path,
			"status", capturingWriter.statusCode,
			"duration_ms", time.Since(startTime).Milliseconds(),
		)
	})
}
