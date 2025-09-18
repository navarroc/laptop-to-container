#!/bin/sh

# exit on error, with error code
set -e

# use new docker build options
export DOCKER_BUILDKIT=1

# use DEBUG=echo ./release.sh to print all commands
export DEBUG=${DEBUG:-""}

CUDA_VERSION=${CUDA_VERSION:-"11.8"}

# TODO - tag come from the script
${DEBUG} docker build --no-cache --build-arg CUDA_VERSION="${CUDA_VERSION}" --progress=plain --tag l2c/example-5 .

