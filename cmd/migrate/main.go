// Command migrate applies the .sql files in a folder to the database, in filename order,
// and records each applied file in a table called schema_migrations so it runs only once.
//
// It is a separate program from the server on purpose: changing the database structure is
// a deploy step you run deliberately, not something every server instance does on start.
//
// Run it from the shortlink folder:  go run ./cmd/migrate
package main

import (
	"context"
	"flag"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"sort"

	"github.com/jackc/pgx/v5"
)

func main() {
	// A command-line flag: `go run ./cmd/migrate -dir some/other/folder`.
	migrationsFolder := flag.String("dir", "migrations", "folder containing .sql migration files")
	flag.Parse()

	databaseURL := os.Getenv("DATABASE_URL")
	if databaseURL == "" {
		log.Fatal("DATABASE_URL is required")
	}

	ctx := context.Background()

	databaseConnection, err := pgx.Connect(ctx, databaseURL)
	if err != nil {
		log.Fatalf("could not connect to the database: %v", err)
	}
	defer databaseConnection.Close(ctx)

	// This table is the memory of which migrations have already run.
	_, err = databaseConnection.Exec(ctx, `CREATE TABLE IF NOT EXISTS schema_migrations (
		version    TEXT PRIMARY KEY,
		applied_at TIMESTAMPTZ NOT NULL DEFAULT now()
	)`)
	if err != nil {
		log.Fatalf("could not create schema_migrations: %v", err)
	}

	// Find every .sql file, then sort by name so 001_... runs before 002_...
	migrationFiles, err := filepath.Glob(filepath.Join(*migrationsFolder, "*.sql"))
	if err != nil {
		log.Fatal(err)
	}
	sort.Strings(migrationFiles)

	for _, migrationFile := range migrationFiles {
		migrationName := filepath.Base(migrationFile) // e.g. "001_create_links.sql"

		var alreadyApplied bool
		err := databaseConnection.QueryRow(ctx,
			`SELECT EXISTS (SELECT 1 FROM schema_migrations WHERE version = $1)`,
			migrationName,
		).Scan(&alreadyApplied)
		if err != nil {
			log.Fatalf("could not check %s: %v", migrationName, err)
		}
		if alreadyApplied {
			fmt.Println("skip    ", migrationName)
			continue
		}

		migrationSQL, err := os.ReadFile(migrationFile)
		if err != nil {
			log.Fatal(err)
		}

		// A transaction makes the migration and its bookkeeping row succeed together or not
		// at all, so a failed migration never leaves the database half-changed.
		transaction, err := databaseConnection.Begin(ctx)
		if err != nil {
			log.Fatal(err)
		}
		if _, err := transaction.Exec(ctx, string(migrationSQL)); err != nil {
			_ = transaction.Rollback(ctx)
			log.Fatalf("could not apply %s: %v", migrationName, err)
		}
		if _, err := transaction.Exec(ctx, `INSERT INTO schema_migrations (version) VALUES ($1)`, migrationName); err != nil {
			_ = transaction.Rollback(ctx)
			log.Fatalf("could not record %s: %v", migrationName, err)
		}
		if err := transaction.Commit(ctx); err != nil {
			log.Fatal(err)
		}
		fmt.Println("applied ", migrationName)
	}
}
