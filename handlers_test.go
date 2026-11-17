package main

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// Go notes for tests:
//   - A file ending in _test.go is only compiled by `go test`.
//   - A test is a function named TestSomething that takes `t *testing.T`.
//     Calling t.Fatalf or t.Errorf marks the test as failed.
//   - These tests call the handlers directly, with no network and no database.

// fakeLinkStore is an in-memory LinkStore for tests. It satisfies the LinkStore interface
// because it has the same three methods, so NewServer accepts it.
type fakeLinkStore struct {
	destinationsByCode map[string]string
	connectionError    error // set this to simulate the database being down
}

func newFakeLinkStore() *fakeLinkStore {
	return &fakeLinkStore{destinationsByCode: map[string]string{}}
}

func (fake *fakeLinkStore) SaveLink(_ context.Context, shortCode, destinationURL string) error {
	if _, alreadyExists := fake.destinationsByCode[shortCode]; alreadyExists {
		return ErrDuplicateCode
	}
	fake.destinationsByCode[shortCode] = destinationURL
	return nil
}

func (fake *fakeLinkStore) FindDestinationURL(_ context.Context, shortCode string) (string, error) {
	destinationURL, found := fake.destinationsByCode[shortCode]
	if !found {
		return "", ErrLinkNotFound
	}
	return destinationURL, nil
}

func (fake *fakeLinkStore) CheckConnection(context.Context) error {
	return fake.connectionError
}

// sendRequest runs one HTTP request through the handler and returns the recorded response.
func sendRequest(handler http.Handler, method, path, requestBody string) *httptest.ResponseRecorder {
	request := httptest.NewRequest(method, path, strings.NewReader(requestBody))
	responseRecorder := httptest.NewRecorder()
	handler.ServeHTTP(responseRecorder, request)
	return responseRecorder
}

func TestCreateLinkThenFollowIt(t *testing.T) {
	fakeStore := newFakeLinkStore()
	handler := NewServer(fakeStore, "test-version").Routes()

	response := sendRequest(handler, "POST", "/links", `{"url":"https://example.com/page"}`)
	if response.Code != http.StatusCreated {
		t.Fatalf("creating a link: got status %d, body %s", response.Code, response.Body)
	}
	if len(fakeStore.destinationsByCode) != 1 {
		t.Fatalf("expected 1 stored link, got %d", len(fakeStore.destinationsByCode))
	}

	// The code was random, so read it back out of the fake store.
	var shortCode string
	for storedCode := range fakeStore.destinationsByCode {
		shortCode = storedCode
	}

	response = sendRequest(handler, "GET", "/"+shortCode, "")
	if response.Code != http.StatusFound {
		t.Fatalf("following the link: got status %d, want 302", response.Code)
	}
	if location := response.Header().Get("Location"); location != "https://example.com/page" {
		t.Fatalf("redirect Location = %q, want https://example.com/page", location)
	}
}

func TestUnknownCodeReturns404(t *testing.T) {
	handler := NewServer(newFakeLinkStore(), "test-version").Routes()

	response := sendRequest(handler, "GET", "/doesnotexist", "")
	if response.Code != http.StatusNotFound {
		t.Fatalf("got status %d, want 404", response.Code)
	}
}

func TestCreateLinkRejectsBadInput(t *testing.T) {
	handler := NewServer(newFakeLinkStore(), "test-version").Routes()

	// Each entry is: description of the case -> request body that must be rejected.
	badRequestBodies := map[string]string{
		"body is not JSON":     `hello`,
		"url is empty":         `{"url":""}`,
		"url field missing":    `{}`,
		"url is not absolute":  `{"url":"/just/a/path"}`,
		"scheme is ftp":        `{"url":"ftp://example.com/file"}`,
		"scheme is javascript": `{"url":"javascript:alert(1)"}`,
	}

	for description, requestBody := range badRequestBodies {
		response := sendRequest(handler, "POST", "/links", requestBody)
		if response.Code != http.StatusBadRequest {
			t.Errorf("%s: got status %d, want 400", description, response.Code)
		}
	}
}

func TestReadinessReflectsDatabaseAndShowsVersion(t *testing.T) {
	fakeStore := newFakeLinkStore()
	handler := NewServer(fakeStore, "abc123").Routes()

	response := sendRequest(handler, "GET", "/healthz", "")
	if response.Code != http.StatusOK || !strings.Contains(response.Body.String(), "abc123") {
		t.Fatalf("database up: got status %d, body %s", response.Code, response.Body)
	}

	fakeStore.connectionError = errors.New("connection refused")
	response = sendRequest(handler, "GET", "/healthz", "")
	if response.Code != http.StatusServiceUnavailable {
		t.Fatalf("database down: got status %d, want 503", response.Code)
	}
}

func TestLivenessIgnoresDatabase(t *testing.T) {
	fakeStore := newFakeLinkStore()
	fakeStore.connectionError = errors.New("connection refused")
	handler := NewServer(fakeStore, "test-version").Routes()

	response := sendRequest(handler, "GET", "/livez", "")
	if response.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200 even while the database is down", response.Code)
	}
}

func TestGenerateShortCode(t *testing.T) {
	shortCode, err := generateShortCode(shortCodeLength)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(shortCode) != shortCodeLength {
		t.Fatalf("got length %d, want %d", len(shortCode), shortCodeLength)
	}
	for _, character := range shortCode {
		if !strings.ContainsRune(shortCodeAlphabet, character) {
			t.Fatalf("character %q is not in the allowed alphabet", character)
		}
	}
}
