#!/bin/sh

# exit on error, with error code
set -e

# use new docker build options
export DOCKER_BUILDKIT=1

# use DEBUG=echo ./release.sh to print all commands
export DEBUG=${DEBUG:-""}

# TODO - tag come from the script
${DEBUG} docker build --no-cache --progress=plain --tag l2c/example-4 .
#${DEBUG} docker build --progress=plain --tag l2c/example-3 .

