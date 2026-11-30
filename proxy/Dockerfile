FROM alpine:3.23
RUN apk add --no-cache squid
COPY --chmod=0644 squid.conf allowlist.txt /etc/squid/
USER squid
ENTRYPOINT ["squid", "-N", "-f", "/etc/squid/squid.conf"]
