#!/bin/bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: newGolangProject.sh <module-path> [project-directory] [template] [docker]

Templates:
  1) HTTP server
  2) Command-line tool (pflag)
  3) Microservice
  4) Command-line tool (Cobra)

The optional docker argument is "y" or "n".
EOF
}

if [ "$#" -lt 1 ]; then
  usage
  exit 1
fi

PROJECT_NAME=$1
PROJECT_DIRECTORY=${2:-}
TEMPLATE_CHOICE=${3:-}
DOCKER_SUPPORT=${4:-}

if [ -z "$PROJECT_NAME" ]; then
  echo "You must specify a module path as arg1."
  exit 1
fi

PROJECT_DIR_NAME=$(basename "${PROJECT_NAME%/}")

if [ -z "$PROJECT_DIR_NAME" ]; then
  echo "The module path must end with a valid project name."
  exit 1
fi

if [ -n "$PROJECT_DIRECTORY" ]; then
  WORKING_DIRECTORY="$PROJECT_DIRECTORY/$PROJECT_DIR_NAME"
else
  WORKING_DIRECTORY="$PWD/$PROJECT_DIR_NAME"
fi

if [ -e "$WORKING_DIRECTORY" ]; then
  echo "Refusing to overwrite existing directory: $WORKING_DIRECTORY"
  exit 1
fi

if [ -z "$TEMPLATE_CHOICE" ]; then
  echo "Choose a project template:"
  echo "1) HTTP server"
  echo "2) Command-line tool (pflag)"
  echo "3) Microservice"
  echo "4) Command-line tool (Cobra)"
  read -r -p "Enter the number of your choice: " TEMPLATE_CHOICE
fi

case "$TEMPLATE_CHOICE" in
  1|2|3|4) ;;
  *)
    echo "Invalid template choice: $TEMPLATE_CHOICE"
    exit 1
    ;;
esac

echo "Creating $PROJECT_DIR_NAME at $WORKING_DIRECTORY"
mkdir -p "$WORKING_DIRECTORY"
cd "$WORKING_DIRECTORY"

echo "Initializing Go module..."
go mod init "$PROJECT_NAME"

mkdir -p "cmd/$PROJECT_DIR_NAME" internal

case "$TEMPLATE_CHOICE" in
  1)
    echo "Generating HTTP server project..."
    mkdir -p internal/httpserver

    cat >"cmd/$PROJECT_DIR_NAME/main.go" <<EOF
package main

import (
	"log"
	"net/http"
	"os"
	"time"

	"$PROJECT_NAME/internal/httpserver"
)

func main() {
	addr := ":8080"
	if value := os.Getenv("ADDR"); value != "" {
		addr = value
	}

	server := &http.Server{
		Addr:              addr,
		Handler:           httpserver.NewHandler(),
		ReadHeaderTimeout: 5 * time.Second,
	}

	log.Printf("starting server on %s", addr)
	if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		log.Fatal(err)
	}
}
EOF

    cat >internal/httpserver/handler.go <<'EOF'
package httpserver

import (
	"net/http"
)

func NewHandler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		_, _ = w.Write([]byte("Hello, World!\n"))
	})
	return mux
}
EOF

    cat >internal/httpserver/handler_test.go <<'EOF'
package httpserver

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestHandler(t *testing.T) {
	t.Parallel()

	request := httptest.NewRequest(http.MethodGet, "/", nil)
	response := httptest.NewRecorder()
	NewHandler().ServeHTTP(response, request)

	if response.Code != http.StatusOK {
		t.Fatalf("status = %d, want %d", response.Code, http.StatusOK)
	}
}
EOF
    ;;
  2)
    echo "Generating pflag command-line project..."
    go get github.com/spf13/pflag@latest
    mkdir -p internal/greeting

    cat >"cmd/$PROJECT_DIR_NAME/main.go" <<EOF
package main

import (
	"fmt"
	"os"

	"$PROJECT_NAME/internal/greeting"
	"github.com/spf13/pflag"
)

func main() {
	var name string
	pflag.StringVarP(&name, "name", "n", "", "Name to greet")
	pflag.Parse()

	if name == "" {
		fmt.Println("Please provide a name using --name.")
		os.Exit(1)
	}

	fmt.Println(greeting.Hello(name))
}
EOF

    cat >internal/greeting/greeting.go <<'EOF'
package greeting

import "fmt"

func Hello(name string) string {
	return fmt.Sprintf("Hello, %s!", name)
}
EOF

    cat >internal/greeting/greeting_test.go <<'EOF'
package greeting

import "testing"

func TestHello(t *testing.T) {
	t.Parallel()

	if got := Hello("Gopher"); got != "Hello, Gopher!" {
		t.Fatalf("Hello() = %q, want %q", got, "Hello, Gopher!")
	}
}
EOF
    ;;
  3)
    echo "Generating microservice project..."
    mkdir -p internal/api

    cat >"cmd/$PROJECT_DIR_NAME/main.go" <<EOF
package main

import (
	"log"
	"net/http"
	"os"
	"time"

	"$PROJECT_NAME/internal/api"
)

func main() {
	addr := ":8080"
	if value := os.Getenv("ADDR"); value != "" {
		addr = value
	}

	server := &http.Server{
		Addr:              addr,
		Handler:           api.NewHandler(),
		ReadHeaderTimeout: 5 * time.Second,
	}

	log.Printf("starting microservice on %s", addr)
	if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		log.Fatal(err)
	}
}
EOF

    cat >internal/api/handler.go <<'EOF'
package api

import (
	"encoding/json"
	"net/http"
)

func NewHandler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", healthHandler)
	mux.HandleFunc("GET /", rootHandler)
	return mux
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
}

func rootHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(map[string]string{"message": "Microservice is running"})
}
EOF

    cat >internal/api/handler_test.go <<'EOF'
package api

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestHealthEndpoint(t *testing.T) {
	t.Parallel()

	request := httptest.NewRequest(http.MethodGet, "/healthz", nil)
	response := httptest.NewRecorder()
	NewHandler().ServeHTTP(response, request)

	if response.Code != http.StatusOK {
		t.Fatalf("status = %d, want %d", response.Code, http.StatusOK)
	}
}
EOF
    ;;
  4)
    echo "Generating Cobra command-line project..."
    go get github.com/spf13/cobra@latest
    mkdir -p internal/greeting

    cat >"cmd/$PROJECT_DIR_NAME/main.go" <<EOF
package main

import "os"

func main() {
	if err := newRootCommand().Execute(); err != nil {
		os.Exit(1)
	}
}
EOF

    cat >"cmd/$PROJECT_DIR_NAME/root.go" <<EOF
package main

import (
	"fmt"

	"$PROJECT_NAME/internal/greeting"
	"github.com/spf13/cobra"
)

func newRootCommand() *cobra.Command {
	cmd := &cobra.Command{
		Use:   "$PROJECT_DIR_NAME",
		Short: "A new Go command",
	}

	var name string
	cmd.Flags().StringVarP(&name, "name", "n", "", "Name to greet")
	cmd.RunE = func(cmd *cobra.Command, args []string) error {
		if name == "" {
			return fmt.Errorf("provide a name using --name")
		}
		fmt.Fprintln(cmd.OutOrStdout(), greeting.Hello(name))
		return nil
	}

	return cmd
}
EOF

    cat >internal/greeting/greeting.go <<'EOF'
package greeting

import "fmt"

func Hello(name string) string {
	return fmt.Sprintf("Hello, %s!", name)
}
EOF

    cat >internal/greeting/greeting_test.go <<'EOF'
package greeting

import "testing"

func TestHello(t *testing.T) {
	t.Parallel()

	if got := Hello("Gopher"); got != "Hello, Gopher!" {
		t.Fatalf("Hello() = %q, want %q", got, "Hello, Gopher!")
	}
}
EOF
    ;;
esac

go mod tidy
find . -name '*.go' -print0 | xargs -0 gofmt -w

cat >README.md <<EOF
# $PROJECT_DIR_NAME

## Development

\`\`\`sh
go test ./...
go run ./cmd/$PROJECT_DIR_NAME
\`\`\`
EOF

cat >Makefile <<EOF
.PHONY: build test run clean

build:
	go build -o bin/$PROJECT_DIR_NAME ./cmd/$PROJECT_DIR_NAME

test:
	go test -race ./...

run:
	go run ./cmd/$PROJECT_DIR_NAME

clean:
	rm -rf bin
EOF

cat >.gitignore <<'EOF'
bin/
dist/
coverage.out
*.exe
.DS_Store
EOF

mkdir -p .github/workflows

GO_VERSION=$(go version | awk '{print $3}' | sed 's/^go//' | awk -F. '{print $1 "." $2}')

cat >.github/workflows/build.yaml <<EOF
name: build

on:
  push:
  pull_request:

permissions:
  contents: read

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-go@v5
        with:
          go-version: '$GO_VERSION'
          cache: true
      - run: go test -race ./...
      - run: go vet ./...

  build:
    needs: test
    runs-on: ubuntu-latest
    strategy:
      matrix:
        goos: [linux, windows, darwin]
        goarch: [amd64, arm64]
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-go@v5
        with:
          go-version: '$GO_VERSION'
          cache: true
      - name: Build
        run: |
          mkdir -p dist
          extension=""
          if [ "\${{ matrix.goos }}" = "windows" ]; then
            extension=".exe"
          fi
          output="dist/$PROJECT_DIR_NAME-\${{ matrix.goos }}-\${{ matrix.goarch }}\${extension}"
          GOOS=\${{ matrix.goos }} GOARCH=\${{ matrix.goarch }} go build -o "\${output}" ./cmd/$PROJECT_DIR_NAME
EOF

if [ -z "$DOCKER_SUPPORT" ]; then
  read -r -p "Do you want to add Docker support? (y/n): " DOCKER_SUPPORT
fi

if [ "$DOCKER_SUPPORT" = "y" ] || [ "$DOCKER_SUPPORT" = "Y" ]; then
  cat >Dockerfile <<EOF
# syntax=docker/dockerfile:1
FROM golang:$GO_VERSION AS build
WORKDIR /src
COPY go.mod ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/$PROJECT_DIR_NAME ./cmd/$PROJECT_DIR_NAME

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /out/$PROJECT_DIR_NAME /$PROJECT_DIR_NAME
EXPOSE 8080
ENTRYPOINT ["/$PROJECT_DIR_NAME"]
EOF

  cat >.dockerignore <<'EOF'
.git
.github
bin
dist
*.exe
EOF
fi

echo "Initializing git repository..."
git init

echo "Created $WORKING_DIRECTORY"
