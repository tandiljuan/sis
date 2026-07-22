#!/bin/bash

LAMINAR_JOB="dispatcher"
REPO_EVENT="$(echo $@ | jq --raw-output '.event')"
REPO_NAME="$(echo $@ | jq --raw-output '.repository.name')"
REPO_BRANCH="$(echo $@ | jq --raw-output '.ref' | sed -e 's#refs/heads/##')"
REPO_COMMIT="$(echo $@ | jq --raw-output '.commits[0].id')"

LAMINAR_REASON="[${REPO_EVENT}] ${REPO_NAME}:${REPO_BRANCH}" \
LAMINAR_HOST="${LAMINAR_RPC_HOST}:${LAMINAR_RPC_PORT}" \
laminarc queue "${LAMINAR_JOB}" \
    REPO_EVENT="${REPO_EVENT}" \
    REPO_NAME="${REPO_NAME}" \
    REPO_BRANCH="${REPO_BRANCH}" \
    REPO_COMMIT="${REPO_COMMIT}"
