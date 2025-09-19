#!/bin/bash

# Set docker build settings
export DOCKER_BUILDKIT=1

# use DEBUG=echo ./create_docker.sh to print all commands
export DEBUG=${DEBUG:-""}

# TODO add more documentation
APP_DIR="."
APP_MAIN=""

# TODO - get this from the environment.yml file
APP_ENV_NAME=""
DOCKER_TAG=""

while getopts "a:d:e:m:" opt; do
    case $opt in
        a)
            APP_DIR="$OPTARG"
	    ;;
        d)
            DOCKER_TAG="$OPTARG"
	    ;;
        e)
            APP_ENV_NAME="$OPTARG"
	    ;;
        m)
            APP_MAIN="$OPTARG"
	    ;;
    esac
done

echo "Using the follow script parameters"
echo "The source directory of the source code to build is: $APP_DIR"
echo "The name and path to the python executable inside the source directory is: $APP_MAIN"
echo "The environment name to activate is: $APP_ENV_NAME"
echo "The image tag to use for the docker image is: $DOCKER_TAG"

DOCKER_FILE="Dockerfile"
APP_DIR_PATH=""

if [[ "${APP_DIR: -1}" != "/" ]]; then
    APP_DIR_PATH="$APP_DIR/"
fi

APP_MAIN_PATH="./$APP_MAIN"

cp template/Dockerfile.tpl Dockerfile

# Update the run script with user settings
# The run script manages activating the environment in the container
# This will pass in all command line arguments to the tool
sed -e "s|{{ APP_ENVIRONMENT }}|$APP_ENV_NAME|g" \
    -e "s|{{ APP_MAIN }}|$APP_MAIN_PATH|g" \
    template/run_tool.tpl > ${APP_DIR_PATH}run_tool.sh

# Make the run script executable
chmod +x ${APP_DIR_PATH}run_tool.sh

# Build the docker image
${DEBUG} docker build --no-cache --progress=plain -t $DOCKER_TAG -f Dockerfile $APP_DIR


