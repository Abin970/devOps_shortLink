package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// main is where a Go program starts. This one reads its configuration from environment
// variables, connects to Postgres, and serves HTTP until it is told to stop.
//
// A note on `err`: Go functions report failure by returning an error value instead of
// throwing. You will see `if err != nil { ... }` constantly. That is normal Go, not noise.
func main() {
	// Send log lines to stdout, where systemd, Docker and CI all collect them.
	slog.SetDefault(slog.New(slog.NewTextHandler(os.Stdout, nil)))

	// Configuration comes from environment variables. This is the "12-factor" approach:
	// the same build runs everywhere, and only the environment changes.
	listenPort := envOrDefault("PORT", "8080")
	appVersion := envOrDefault("APP_VERSION", "dev")
	databaseURL := os.Getenv("DATABASE_URL")
	if databaseURL == "" {
		slog.Error("DATABASE_URL is required")
		os.Exit(1)
	}

	// This context is cancelled when the process receives Ctrl+C (SIGINT) or SIGTERM.
	// systemd and Docker send SIGTERM when they stop a service.
	shutdownContext, stopSignalHandling := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stopSignalHandling()

	// The pool connects lazily: this call succeeds even if Postgres is down. That is on
	// purpose, so the process stays up and /healthz reports the problem instead of crashing.
	databasePool, err := pgxpool.New(shutdownContext, databaseURL)
	if err != nil {
		slog.Error("DATABASE_URL is not valid", "err", err)
		os.Exit(1)
	}
	defer databasePool.Close()

	linkStore := &PostgresLinkStore{connectionPool: databasePool}

	httpServer := &http.Server{
		Addr:    ":" + listenPort, // ":8080" means port 8080 on all network interfaces
		Handler: NewServer(linkStore, appVersion).Routes(),

		// Timeouts stop slow or stuck clients from holding connections open forever.
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      10 * time.Second,
		IdleTimeout:       60 * time.Second,
	}

	// "go func() {...}()" starts a goroutine: a lightweight task that runs alongside main.
	// This one waits for the stop signal, then gives in-flight requests 10 seconds to finish.
	go func() {
		<-shutdownContext.Done() // blocks here until the signal arrives
		gracePeriodContext, cancelGracePeriod := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancelGracePeriod()
		_ = httpServer.Shutdown(gracePeriodContext)
	}()

	slog.Info("listening", "addr", httpServer.Addr, "version", appVersion)

	// ListenAndServe blocks while the server runs. After a graceful Shutdown it returns
	// http.ErrServerClosed, which is expected and is not a failure.
	if err := httpServer.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		slog.Error("server failed", "err", err)
		os.Exit(1)
	}
	slog.Info("stopped")
}

// envOrDefault returns the environment variable's value, or defaultValue if it is empty or unset.
func envOrDefault(variableName, defaultValue string) string {
	if value := os.Getenv(variableName); value != "" {
		return value
	}
	return defaultValue
}
