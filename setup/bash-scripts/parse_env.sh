#!/usr/bin/env bash

if [[ ! -f .env ]]; then
  echo ".env file not found. Copy sample.env to .env and fill in the required values." >&2
  exit 1
fi

set -a
source .env
set +a
