#!/bin/sh

# exit on error, with error code
set -e

# use new docker build options
export DOCKER_BUILDKIT=1

# use DEBUG=echo ./release.sh to print all commands
export DEBUG=${DEBUG:-""}

# TODO - later, we should probably need to support adding build arguments 
#export REACT_APP_ENV=${REACT_APP_ENV:-"development"}

# TODO - tag come from the script

${DEBUG} docker build --no-cache --progress=plain --tag l2c/example-1 .
