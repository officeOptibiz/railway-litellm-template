# Pinned by digest so a template deploy is reproducible and cannot break when
# upstream moves the main-stable tag. Bump deliberately when testing a new release.
FROM ghcr.io/berriai/litellm-database:main-stable@sha256:4b3226f4ccd7793d7dca6862d3681604d7ab640d8d6285be6061fd48514e6e71

# Config baked into the image so the proxy boots with sane defaults.
# Users override models via the LITELLM_CONFIG_URL variable or the admin UI.
COPY config.yaml /app/config.yaml
COPY entrypoint.sh /app/entrypoint.sh

RUN chmod +x /app/entrypoint.sh

EXPOSE 4000

ENTRYPOINT ["/app/entrypoint.sh"]
