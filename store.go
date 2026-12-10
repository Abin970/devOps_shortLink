package main

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Go notes for this file:
//   - Every .go file starts with "package <name>". All files in one folder share a package,
//     so handlers.go can use anything defined here without importing it.
//   - Names starting with a capital letter (LinkStore, ErrLinkNotFound) are visible to other
//     packages. Lowercase names (postgresUniqueViolation) are private to this package.
//   - A function can return more than one value. By convention the last one is an `error`,
//     and it is nil when everything worked.

// Postgres reports "this value already exists in a UNIQUE column" with this error code.
const postgresUniqueViolation = "23505"

// Errors the storage layer can return. The handlers compare against these with errors.Is,
// so they never need to know anything about Postgres.
var (
	ErrLinkNotFound  = errors.New("link not found")
	ErrDuplicateCode = errors.New("short code already exists")
)

// LinkStore is an interface: a list of methods something must have to be used as a store.
// Go interfaces are satisfied implicitly, with no "implements" keyword. Anything that has
// these three methods counts as a LinkStore.
//
// Why bother: the real server uses PostgresLinkStore, and the tests use a tiny in-memory
// fake, so tests run without a database.
type LinkStore interface {
	// SaveLink stores a new short code and the URL it redirects to.
	SaveLink(ctx context.Context, shortCode, destinationURL string) error

	// FindDestinationURL returns the URL for a short code, or ErrLinkNotFound.
	FindDestinationURL(ctx context.Context, shortCode string) (string, error)

	// CheckConnection returns nil only if the database answers.
	CheckConnection(ctx context.Context) error
}

// PostgresLinkStore is the real LinkStore, backed by a Postgres connection pool.
// A pool keeps several connections open and lends one out per query.
//
// The ctx (context) parameter in every method carries cancellation and deadlines.
// If the HTTP client disconnects, the context is cancelled and the query stops.
type PostgresLinkStore struct {
	connectionPool *pgxpool.Pool
}

// SaveLink inserts a row into the links table.
func (store *PostgresLinkStore) SaveLink(ctx context.Context, shortCode, destinationURL string) error {
	// $1 and $2 are placeholders. Postgres receives the values separately from the SQL text,
	// which is what prevents SQL injection. Never build SQL by joining strings.
	// The underscore "_" discards a return value we don't need (here: the command result).
	_, err := store.connectionPool.Exec(ctx,
		`INSERT INTO links (code, url) VALUES ($1, $2)`,
		shortCode, destinationURL,
	)

	// errors.As checks whether err is (or wraps) a Postgres error, and if so copies it
	// into postgresError so we can read its Code.
	var postgresError *pgconn.PgError
	if errors.As(err, &postgresError) && postgresError.Code == postgresUniqueViolation {
		return ErrDuplicateCode
	}
	return err
}

// FindDestinationURL looks up the URL stored for a short code.
func (store *PostgresLinkStore) FindDestinationURL(ctx context.Context, shortCode string) (string, error) {
	var destinationURL string

	// QueryRow(...).Scan(&x) runs the query and copies the result column into x.
	// The & means "the address of destinationURL", so Scan can write into it.
	err := store.connectionPool.QueryRow(ctx,
		`SELECT url FROM links WHERE code = $1`,
		shortCode,
	).Scan(&destinationURL)

	if errors.Is(err, pgx.ErrNoRows) {
		return "", ErrLinkNotFound
	}
	return destinationURL, err
}

// CheckConnection asks Postgres to answer a trivial request.
func (store *PostgresLinkStore) CheckConnection(ctx context.Context) error {
	return errors.New("deliberate failure for the rollack drill")
}
