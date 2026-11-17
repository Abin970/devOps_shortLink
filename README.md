# Shortlink

A small URL shortener API written in Go, backed by Postgres.

| Endpoint | What it does |
|---|---|
| `POST /links` | Body `{"url": "https://..."}`. Returns `201` and `{"code": "...", "url": "..."}` |
| `GET /{code}` | `302` redirect to the stored URL, or `404` |
| `GET /healthz` | `200` only if the database answers. Also returns the running version |
| `GET /livez` | `200` while the process is alive, regardless of the database |

## Configuration

All configuration comes from environment variables.

| Variable | Required | Default | Meaning |
|---|---|---|---|
| `DATABASE_URL` | yes | none | Postgres connection string |
| `PORT` | no | `8080` | Port to listen on |
| `APP_VERSION` | no | `dev` | Returned by `/healthz`. CI sets it to the commit SHA |

## Run it locally

You need Go (1.25 or newer, see `go.mod`) and Docker.

**1. Start Postgres.** Host port 5434 avoids clashing with other Postgres containers on 5432 and 5433. The named volume keeps the data when the container is removed.

```bash
docker run -d --name shortlink-pg \
  -e POSTGRES_USER=shortlink -e POSTGRES_PASSWORD=dev -e POSTGRES_DB=shortlink \
  -p 5434:5432 -v shortlink-pgdata:/var/lib/postgresql/data \
  postgres:16
```

**2. Set the connection string** (used by every command below):

```bash
export DATABASE_URL='postgresql://shortlink:dev@localhost:5434/shortlink'
```

**3. Create the tables.** Safe to run more than once. Applied files are skipped.

```bash
go run ./cmd/migrate
```

**4. Run the tests.** They use an in-memory fake store, so they don't need Postgres.

```bash
go test ./...
```

**5. Start the server.**

```bash
go run .
```

**6. Try it** from another terminal:

```bash
curl -i localhost:8080/healthz
curl -s -X POST localhost:8080/links -d '{"url":"https://go.dev/tour/"}'
curl -i localhost:8080/<code-from-the-previous-command>     # expect 302
```

Stop and remove the database container (the data stays in the volume):

```bash
docker rm -f shortlink-pg
```

## Build a Linux binary for a server

```bash
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o shortlink .
```

Use `GOARCH=arm64` for Arm servers. `CGO_ENABLED=0` makes a static binary with no system library dependencies.

## Reading the code

Start with `main.go`, then `handlers.go`, then `store.go`.

| File | Contents |
|---|---|
| `main.go` | Reads configuration, connects to Postgres, starts the HTTP server, shuts down cleanly on SIGTERM |
| `handlers.go` | The four endpoints, URL validation, short code generation, request logging |
| `store.go` | The `LinkStore` interface and the Postgres implementation |
| `handlers_test.go` | Tests using a fake store |
| `cmd/migrate/main.go` | Applies the `.sql` files in `migrations/` once each |
| `migrations/` | Database structure changes, applied in filename order |
