FROM debian:bookworm-slim

# fortune-mod + cowsay install into /usr/games, so add it to PATH
RUN apt-get update \
 && apt-get install -y --no-install-recommends fortune-mod fortunes-min cowsay netcat-openbsd \
 && rm -rf /var/lib/apt/lists/*
ENV PATH="/usr/games:${PATH}"

# Run as a non-root user; the script creates a FIFO ("response") in its working dir
RUN useradd --system --create-home --uid 10001 wisecow
WORKDIR /app
COPY --chown=wisecow:wisecow wisecow.sh .
RUN chmod +x wisecow.sh
USER 10001

EXPOSE 4499
CMD ["./wisecow.sh"]
