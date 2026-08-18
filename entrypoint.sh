#!/bin/sh
set -e

# Railway exposes Redis as a single REDIS_URL. LiteLLM's cache config wants
# host/port/password separately, so split the URL into those parts.
# Format: redis://default:PASSWORD@HOST:PORT
if [ -n "$REDIS_URL" ] && [ -z "$REDISHOST" ]; then
  stripped=${REDIS_URL#*://}

  # Credentials are only present when the URL contains an "@". Without this
  # check a passwordless redis://host:port would yield the port as password.
  case "$stripped" in
    *@*)
      credentials=${stripped%@*}
      hostport=${stripped##*@}
      REDISPASSWORD=${credentials##*:}
      ;;
    *)
      hostport=$stripped
      REDISPASSWORD=""
      ;;
  esac

  REDISHOST=${hostport%%:*}
  case "$hostport" in
    *:*) REDISPORT=${hostport##*:} ;;
    *)   REDISPORT=6379 ;;
  esac

  export REDISHOST REDISPORT REDISPASSWORD
fi

# Disable the cache block entirely when no Redis is attached, otherwise the
# proxy fails its first cached call instead of just running uncached.
if [ -z "$REDISHOST" ]; then
  echo "No Redis detected — starting without response caching."
  sed -i 's/^  cache: true/  cache: false/' /app/config.yaml
elif [ -z "$REDISPASSWORD" ]; then
  # An empty password would be sent as a literal AUTH; drop the line instead.
  echo "Redis has no password — caching without AUTH."
  sed -i '/^    password: os.environ\/REDISPASSWORD$/d' /app/config.yaml
fi

# Allow users to point at their own config without rebuilding the image.
if [ -n "$LITELLM_CONFIG_URL" ]; then
  echo "Fetching config from LITELLM_CONFIG_URL"
  wget -qO /app/config.yaml "$LITELLM_CONFIG_URL"
fi

# Honour the platform's PORT when it sets one; fall back to LiteLLM's 4000.
# Railway routes to the port it detects, so binding anywhere else yields 502.
exec litellm \
  --config /app/config.yaml \
  --host 0.0.0.0 \
  --port "${PORT:-4000}"
