FROM debian:bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      libgl1 libgles2 libx11-6 libxext6 \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY exports/wrs_server /app/wrs_server
# Root-owned and not writable by the runtime user — the server cannot replace its own binary.
RUN chmod 755 /app/wrs_server

# Runs as UID/GID 10001, never root. On the host the /data and /certs mounts must belong to 10001:10001
# (privkey.pem 600, fullchain.pem 644).
RUN useradd --system --uid 10001 --home-dir /data --shell /usr/sbin/nologin wrs

# Godot 4 stores user:// under $XDG_DATA_HOME/godot/app_userdata/<project>/
# Setting XDG_DATA_HOME=/data and mounting /data as a volume keeps saves
# outside the container so image rebuilds do not destroy running sessions.
# Everything the server writes is user:// (mp_saves/, logs/ incl. godot.log, llm_log.txt, llm_eval.jsonl),
# so the image also runs with --read-only + --tmpfs /tmp: config and cache go to /tmp.
ENV XDG_DATA_HOME=/data XDG_CONFIG_HOME=/tmp/config XDG_CACHE_HOME=/tmp/cache
VOLUME /data

# LLM inference endpoint for server-side LLM AI players (FUT-37). The llama-server runs on a SEPARATE
# machine on the LAN — not in this image, not on the Docker host. There is no useful baked default
# (the code default 127.0.0.1:8001 would be the container itself). Point the server at that machine at
# deploy time, preferably via the server CLI flag (alongside the other -- args):
#     docker run ... chrbayer/wrs-server:latest \
#       --log-level=full --tls-cert=... --llm-endpoint=http://192.168.1.50:8001/v1/chat/completions
# Grammar follows --llm-endpoint unless a separate --llm-grammar-endpoint=... is given.
# Env vars WRS_LLM_ENDPOINT / WRS_LLM_GRAMMAR_ENDPOINT also work (docker run -e ...); the CLI flag wins.

EXPOSE 7778

USER 10001:10001

# Arguments after the image name REPLACE the CMD — repeat --log-level=full there, or MP game logging is
# off (GameLogger only reads it after '--', and its default is off). No leading '--': the ENTRYPOINT has it.
ENTRYPOINT ["/app/wrs_server", "--headless", "--"]
CMD ["--log-level=full"]
