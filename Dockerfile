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
EXPOSE 7778

ENTRYPOINT ["/app/wrs_server", "--headless", "--", "--log-level=full"]
