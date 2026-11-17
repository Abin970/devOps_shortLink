# Build stage: compile both programs (the server and the migration tool) as static Linux binaries.
# The Go version must be at least the one in go.mod (1.25).
FROM golang:1.25-alpine AS build
WORKDIR /src

# Copy the module files first so the dependency layer is cached between builds.
COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/shortlink . \
 && CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/migrate ./cmd/migrate

# Runtime stage: no shell, no package manager, runs as a non-root user.
FROM gcr.io/distroless/static-debian12:nonroot
WORKDIR /app
COPY --from=build /out/shortlink /out/migrate ./
COPY migrations ./migrations

# The server reads PORT, DATABASE_URL and APP_VERSION from the environment.
ENV PORT=8080
EXPOSE 8080

# 65532 is the "nonroot" user in the distroless image.
USER 65532:65532
ENTRYPOINT ["/app/shortlink"]
