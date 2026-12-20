FROM golang:1.27.4-alpine3.23 AS go
WORKDIR /app
COPY ./go.mod ./go.sum ./
RUN go mod download
COPY . .
ARG VERSION=dev
RUN CGO_ENABLED=0 go build -tags nosqlite,web \
      -ldflags="-s -w -X github.com/GopeedLab/gopeed/pkg/base.Version=$VERSION -X github.com/GopeedLab/gopeed/pkg/base.InDocker=true" \
      -o dist/tidespeed github.com/GopeedLab/gopeed/cmd/web

FROM alpine:3.23
LABEL maintainer="seasea1010"
WORKDIR /app
COPY --from=go /app/dist/tidespeed ./
COPY entrypoint.sh ./entrypoint.sh
RUN apk update && \
    apk add --no-cache su-exec ; \
    chmod +x ./entrypoint.sh && \
    rm -rf /var/cache/apk/*
VOLUME ["/app/storage"]
ENV PUID=0 PGID=0 UMASK=022
EXPOSE 9999
ENTRYPOINT ["./entrypoint.sh"]
# Bind all interfaces inside the container; web authentication is required
# for non-loopback binds, so set TIDESPEED_PASSWORD (and optionally
# TIDESPEED_USERNAME) in the environment. The legacy GOPEED_USERNAME /
# GOPEED_PASSWORD names are also accepted.
CMD ["-A", "0.0.0.0"]
