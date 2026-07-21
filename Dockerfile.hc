# syntax=docker/dockerfile:1

# Stage 1: Build frontend (native on build platform - fast)
FROM --platform=$BUILDPLATFORM node:24.18.0-alpine AS frontend
WORKDIR /build
ENV PNPM_CACHE_FOLDER=.cache/pnpm/
ENV PUPPETEER_SKIP_DOWNLOAD=true
ENV CYPRESS_INSTALL_BINARY=0
COPY frontend/pnpm-lock.yaml frontend/package.json frontend/pnpm-workspace.yaml ./
RUN npm install -g corepack && corepack enable && pnpm install --frozen-lockfile
COPY frontend/ ./
ARG RELEASE_VERSION=dev
ENV VIKUNJA_FRONTEND_BASE=/vikunja/
RUN echo "{\"VERSION\": \"${RELEASE_VERSION}\"}" > src/version.json && pnpm run build

# Stage 2: Build Go binary (native on build platform, CGO cross-compile via TARGETOS/TARGETARCH)
FROM --platform=$BUILDPLATFORM golang:1.26-alpine AS gobuild
RUN apk add --no-cache gcc musl-dev zig
ARG TARGETOS TARGETARCH
WORKDIR /go/src/code.vikunja.io/api
COPY go.mod go.sum ./
RUN go mod download
COPY . ./
COPY --from=frontend /build/dist ./frontend/dist
RUN if [ "$TARGETARCH" = "amd64" ]; then \
      CC="zig cc -target x86_64-linux-musl" CXX="zig c++ -target x86_64-linux-musl" \
      CGO_ENABLED=1 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -ldflags="-s -w" -o /tmp/vikunja . ; \
    elif [ "$TARGETARCH" = "arm64" ]; then \
      CC="zig cc -target aarch64-linux-musl" CXX="zig c++ -target aarch64-linux-musl" \
      CGO_ENABLED=1 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -ldflags="-s -w" -o /tmp/vikunja . ; \
    else \
      CGO_ENABLED=1 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -ldflags="-s -w" -o /tmp/vikunja . ; \
    fi

# Stage 3: Final image
FROM scratch
WORKDIR /app/vikunja
ENTRYPOINT [ "/app/vikunja/vikunja" ]
EXPOSE 3456
COPY --from=gobuild /tmp/vikunja /app/vikunja/vikunja
COPY --from=gobuild /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
USER 1000
ENV VIKUNJA_SERVICE_ROOTPATH=/app/vikunja/
ENV VIKUNJA_DATABASE_PATH=/db/vikunja.db
