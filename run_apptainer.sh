#!/bin/bash

# TODO default to empty after testing
# use DEBUG=echo ./create_docker.sh to print all commands
export DEBUG=${DEBUG:-"echo"}

SERVER=""

# WORKDIR inside docker container
APP_DIR=""

DOCKER_TAG="latest"

IMAGE_NAME=""

while getopts "a:di:hm:r:" opt; do

    case $opt in
        a)
            APP_DIR="$OPTARG"
        ;;
        d)
            DOCKER_TAG="$OPTARG"
        ;;
        i)
            IMAGE_NAME="$OPTARG"
        ;;
        h)
            HELP=YES
        ;;
        r)
            SERVER="$OPTARG"
        ;;
    esac
done

if [ "$IMAGE_NAME" == "" ]; then
    HELP="YES"
fi

if [ "$HELP" == "YES" ]; then
    echo "Usage : $0 <-a app WORKDIR directory > <-d docker tag> <-e environment file> [-r container registry] [-h]"
    echo ""
    echo "-a directory  : WORKDIR directory of container image"
    echo "-d tag        : docker tag of the image to pull, default is latest."
    echo "-h            : this help text"
    echo "-i image      : Container image to pull from registry"
    echo "-r registry   : container registry to pull image"
    exit 0
fi

# Assume the user is logged in and has credentials locally

# Assumption is server would contain full path to the registry
echo "Server is: $SERVER"
echo "Image is $IMAGE_NAME"
echo "DOCKER tag is $DOCKER_TAG"

FULL_IMAGE_PATH=""

if [[ "${SERVER: -1}" != "/" ]]; then
    echo "test server missing slash"
    FULL_IMAGE_PATH="$SERVER/$IMAGE_NAME:$DOCKER_TAG"
else
    echo "test server ends in slash"
    FULL_IMAGE_PATH=$SERVER$IMAGE_NAME:$DOCKER_TAG
fi

echo "Full image page is $FULL_IMAGE_PATH"

# Assumption is this is a docker image
# TODO support other image registries (e.g. singularity)
# TODO need to build the apptainer pull command from the CLI parameters
$DEBUG apptainer pull docker://${FULL_IMAGE_PATH}

SIF_IMAGE_NAME="${IMAGE_NAME}_${DOCKER_TAG}.sif"
echo "SIF Image Name: $SIF_IMAGE_NAME"

# Run container image
# TODO run commands should be configured from the script
if [ "$APP_DIR" != "" ]; then
    $DEBUG srun -A ncsa-ic --partition=IllinoisComputes --time=00:05:00 --nodes=1 --ntasks-per-node=1 --pty apptainer run --cwd $APP_DIR l2c-example-1_latest.sif
else
    $DEBUG srun -A ncsa-ic --partition=IllinoisComputes --time=00:05:00 --nodes=1 --ntasks-per-node=1 --pty apptainer run l2c-example-1_latest.sif
fi


