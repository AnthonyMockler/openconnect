#!/usr/bin/env sh
set -eu

if [ -z "${BASIC_AUTH_USERNAME:-}" ]; then
  echo "ERROR: BASIC_AUTH_USERNAME is required." >&2
  exit 1
fi

if [ -z "${BASIC_AUTH_PASSWORD:-}" ]; then
  echo "ERROR: BASIC_AUTH_PASSWORD is required." >&2
  exit 1
fi

BASIC_AUTH_REALM="${BASIC_AUTH_REALM:-OpenConnect}"
REALM_ESCAPED=$(printf '%s' "$BASIC_AUTH_REALM" | sed 's/[\/&"]/\\&/g')
sed "s/__BASIC_AUTH_REALM__/${REALM_ESCAPED}/g" /app/docker/nginx.conf > /etc/nginx/nginx.conf

htpasswd -Bbn "$BASIC_AUTH_USERNAME" "$BASIC_AUTH_PASSWORD" > /etc/nginx/.htpasswd
chmod 644 /etc/nginx/.htpasswd

streamlit run interactive.py \
  --server.address=127.0.0.1 \
  --server.port=8502 \
  --server.headless=true &
STREAMLIT_PID=$!

nginx -g "daemon off;" &
NGINX_PID=$!

shutdown() {
  kill "$NGINX_PID" "$STREAMLIT_PID" 2>/dev/null || true
}

trap 'shutdown; exit 0' INT TERM

while :; do
  if ! kill -0 "$STREAMLIT_PID" 2>/dev/null; then
    echo "ERROR: Streamlit process exited unexpectedly." >&2
    kill "$NGINX_PID" 2>/dev/null || true
    wait "$NGINX_PID" 2>/dev/null || true
    wait "$STREAMLIT_PID" 2>/dev/null || true
    exit 1
  fi

  if ! kill -0 "$NGINX_PID" 2>/dev/null; then
    echo "ERROR: Nginx process exited unexpectedly." >&2
    kill "$STREAMLIT_PID" 2>/dev/null || true
    wait "$STREAMLIT_PID" 2>/dev/null || true
    wait "$NGINX_PID" 2>/dev/null || true
    exit 1
  fi

  sleep 2
done
