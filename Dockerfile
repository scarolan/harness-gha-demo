# Multi-arch without emulation: the Go stage runs on the builder's own CPU and cross-compiles
# for each target, and the final stage only copies the binary. GitHub's x86 runners build the
# arm64 image that Rancher Desktop on Apple Silicon runs, and the amd64 one a cloud cluster runs.
FROM --platform=$BUILDPLATFORM golang:1.27-alpine AS build
ARG TARGETOS TARGETARCH
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -ldflags="-s -w" -o /sda-showcase .

FROM scratch
COPY --from=build /sda-showcase /sda-showcase
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/sda-showcase"]
