#!/bin/bash

echo "----------------------------------------"
echo "Ths is the Hello Webhook!"
echo "========================="
echo
echo "## Environment Variables:"
echo
printenv | sort
echo
echo "## Post Data:"
echo
echo "$@"
echo
echo "## Call to Laminar:"
LAMINAR_HOST="${LAMINAR_RPC_HOST}:${LAMINAR_RPC_PORT}" \
laminarc queue hello POST_DATA="${@}"
echo "----------------------------------------"
