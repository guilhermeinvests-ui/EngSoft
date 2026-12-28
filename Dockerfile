# EngSoft — Play Framework 1.4.5 (Java 8) + AngularJS, revived as-is.
# The original `play` launcher is a Python 2 script; scripts/play.sh
# reproduces the java command it builds, so no Python 2 is needed here.
FROM eclipse-temurin:8-jdk-jammy

ARG PLAY_VERSION=1.4.5
# SHA-256 of play-1.4.5.zip from the official playframework/play1
# GitHub release (the release publishes no digest of its own).
ARG PLAY_SHA256=39384a73614cce987eaeb23614247d4740c2ba1486c9dbd28fe46bb34d52a74b

ENV PLAY_HOME=/opt/play-1.4.5 \
    HTTP_PORT=9000

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl unzip \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL -o /tmp/play.zip \
      "https://github.com/playframework/play1/releases/download/${PLAY_VERSION}/play-${PLAY_VERSION}.zip" \
 && echo "${PLAY_SHA256}  /tmp/play.zip" | sha256sum -c - \
 && unzip -q /tmp/play.zip -d /opt \
 && rm /tmp/play.zip

WORKDIR /app
COPY . .
# Strip CRLF in case the checkout came from Windows with autocrlf on:
# a \r in the shebang line stops the entrypoint from running.
RUN sed -i 's/\r$//' scripts/play.sh \
 && chmod +x scripts/play.sh \
 && useradd --system --home /app engsoft \
 && mkdir -p tmp logs test-result \
 && chown -R engsoft /app
USER engsoft

EXPOSE 9000
HEALTHCHECK --interval=10s --timeout=5s --start-period=40s --retries=6 \
    CMD curl -fs http://localhost:9000/ > /dev/null || exit 1

ENTRYPOINT ["scripts/play.sh"]
CMD ["run"]
