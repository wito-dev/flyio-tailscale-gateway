# NetBird management server, dashboard and TLS in one image: a Fly machine runs
# a single image, and upstream ships these as separate containers.
FROM docker.io/netbirdio/dashboard:v2.104.0 AS dashboard
ENV NETBIRD_MGMT_API_ENDPOINT=https://netbird.wito.dev \
    NETBIRD_MGMT_GRPC_API_ENDPOINT=https://netbird.wito.dev \
    AUTH_AUTHORITY=https://netbird.wito.dev/oauth2 \
    AUTH_AUDIENCE=netbird-dashboard \
    AUTH_CLIENT_ID=netbird-dashboard \
    AUTH_SUPPORTED_SCOPES="openid profile email groups" \
    AUTH_REDIRECT_URI=/nb-auth \
    AUTH_SILENT_REDIRECT_URI=/nb-silent-auth \
    USE_AUTH0=false
# Renders the static files; the policy it writes for nginx becomes a Caddy
# snippet.
RUN bash /usr/local/init_react_envs.sh true \
 && sed -n 's/^ *add_header Content-Security-Policy \("[^"]*"\) always;$/header Content-Security-Policy \1/p' \
      /etc/nginx/http.d/default.conf | head -1 > /csp.caddy \
 && grep -q "connect-src 'self' .*netbird.wito.dev" /csp.caddy

FROM docker.io/library/caddy:2.11.9 AS caddy

FROM docker.io/netbirdio/netbird-server:0.86.0
COPY --from=caddy /usr/bin/caddy /usr/bin/caddy
COPY --from=dashboard /usr/share/nginx/html /srv/dashboard
COPY --from=dashboard /csp.caddy /etc/caddy/csp.caddy
COPY Caddyfile /etc/caddy/Caddyfile
COPY config.yaml /etc/netbird/config.yaml
COPY start.sh /start.sh
ENTRYPOINT ["/usr/bin/bash", "/start.sh"]
CMD []
