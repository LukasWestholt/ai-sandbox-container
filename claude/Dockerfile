FROM debian:trixie-slim

# Remote Control needs 2.1.326 or newer to work through a CONNECT-only proxy.
# Checksum: downloads.claude.ai/claude-code-releases/<version>/manifest.json
ARG CLAUDE_VERSION=2.1.332
ARG CLAUDE_SHA256=a2df1f41bb00250992926420d0063f89b127cb81abdd284dbefb80c50ff1d026

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git jq \
 && rm -rf /var/lib/apt/lists/*

# root-owned, so nothing running as dev can replace it
RUN curl -fsSL -o /usr/local/bin/claude \
      "https://downloads.claude.ai/claude-code-releases/${CLAUDE_VERSION}/linux-x64/claude" \
 && echo "${CLAUDE_SHA256}  /usr/local/bin/claude" | sha256sum -c - \
 && chmod 0755 /usr/local/bin/claude

RUN useradd --create-home --uid 1000 dev \
 && install -d -o dev -g dev /home/dev/.claude /home/dev/work /home/dev/.cache

COPY --chmod=0644 managed-settings.json /etc/claude-code/managed-settings.json
COPY --chmod=0644 gitconfig /etc/gitconfig

ENV CLAUDE_CONFIG_DIR=/home/dev/.claude \
    DISABLE_AUTOUPDATER=1 \
    DISABLE_TELEMETRY=1 \
    DISABLE_ERROR_REPORTING=1

USER dev
WORKDIR /home/dev/work
CMD ["claude", "remote-control", "--name", "winbox", "--spawn", "same-dir", "--permission-mode", "auto"]
