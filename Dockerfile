FROM debian:bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      libgl1 libgles2 libx11-6 libxext6 \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY exports/wrs_server /app/wrs_server
RUN chmod +x /app/wrs_server

# Godot 4 stores user:// under $XDG_DATA_HOME/godot/app_userdata/<project>/
# Setting XDG_DATA_HOME=/data and mounting /data as a volume keeps saves
# outside the container so image rebuilds do not destroy running sessions.
ENV XDG_DATA_HOME=/data
VOLUME /data

# LLM inference endpoint for server-side LLM AI players (FUT-37). The llama-server runs on a SEPARATE
# machine on the LAN — not in this image, not on the Docker host. So there is no useful baked default
# (the code default 127.0.0.1:8001 would be the container itself). Set it to that machine's address at
# deploy time, e.g.:
#     docker run ... -e WRS_LLM_ENDPOINT=http://192.168.1.50:8001/v1/chat/completions ...
# GRAMMAR defaults to ENDPOINT; only set WRS_LLM_GRAMMAR_ENDPOINT for a separate grammar instance.
# (Intentionally left unset here so the value is an explicit, per-deployment decision.)

EXPOSE 7778

ENTRYPOINT ["/app/wrs_server", "--headless", "--", "--log-level=full"]
