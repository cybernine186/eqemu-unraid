# ==========================================================
# Stage 1: Build documentation using MkDocs
# ==========================================================
FROM python:3.12-slim AS docs-builder

WORKDIR /build

RUN apt-get update && \
    apt-get upgrade -y --no-install-recommends && \
    apt-get install -y --no-install-recommends \
    git \
    && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir \
    mkdocs-material \
    mkdocs-git-committers-plugin \
    mkdocs-git-revision-date-localized-plugin \
    mkdocs-glightbox

ARG EQEMU_DOCS_BRANCH=main

RUN git clone --branch ${EQEMU_DOCS_BRANCH} \
    https://github.com/EQEmu/eqemu-docs-v2.git .

# Generate the documentation website
RUN mkdocs build

# ==========================================================
# Stage 2: Compile Go application
# ==========================================================
FROM golang:1.27.5-bookworm AS go-builder

WORKDIR /build

ARG EQEMU_DOCS_BRANCH=main

RUN git clone --branch ${EQEMU_DOCS_BRANCH} \
    https://github.com/EQEmu/eqemu-docs-v2.git .

RUN go mod download

RUN CGO_ENABLED=0 GOOS=linux \
    go build -ldflags="-s -w" -o /docs-server .

# ==========================================================
# Stage 3: Runtime
# ==========================================================
FROM debian:12-slim

ENV TZ=Etc/UTC \
    HTTP_PORT=8081 \
    ENV_PROD=true

RUN apt-get update && apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
    ca-certificates \
    tzdata \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=go-builder /docs-server /app/docs-server

# Include the repository's actual environment template
COPY --from=go-builder /build/.env.example /app/.env

# Include generated documentation
COPY --from=docs-builder /build/site/ /app/public/

EXPOSE 8081

ENTRYPOINT ["/app/docs-server"]
