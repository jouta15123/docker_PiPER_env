#!/bin/sh
set -eu

export DOCKER_BUILDKIT=1

IMAGE_NAME="${IMAGE_NAME:-docker-piper-env-template2}"

docker build \
  --progress=plain \
  -t "${IMAGE_NAME}" \
  .
