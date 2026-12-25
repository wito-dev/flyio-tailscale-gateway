# Fly mounts volumes owned by root; hand /certs to the image's own user before
# dropping to it. The proxy must not run as root (its embedded client breaks).
FROM docker.io/netbirdio/reverse-proxy:0.86.0
USER root
ENTRYPOINT ["/busybox/sh", "-c", "chown -R 1000:1000 /certs && exec setuidgid netbird /go/bin/netbird-proxy"]
