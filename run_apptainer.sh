#!/bin/bash

# TODO default to empty after testing
# use DEBUG=echo ./create_docker.sh to print all commands
export DEBUG=${DEBUG:-""}

SERVER=""

# WORKDIR inside docker container
APP_DIR=""
DOCKER_TAG="latest"
IMAGE_NAME=""
ACCOUNT_NAME=""
PARTITION=""
# Any mounts to bind to the container
BINDINGS=""
NUM_GPUS=0

while getopts "a:b:d:g:h:i:m:p:r:w:" opt; do

    case $opt in
        a)
            ACCOUNT_NAME="$OPTARG"
        ;;
        b)
            BINDINGS="$OPTARG"
        ;;
        d)
            DOCKER_TAG="$OPTARG"
        ;;
        g)
            NUM_GPUS="$OPTARG"
        ;;
        h)
            HELP=YES
        ;;
        i)
            IMAGE_NAME="$OPTARG"
        ;;
        p)
            PARTITION="$OPTARG"
        ;;
        r)
            SERVER="$OPTARG"
        ;;
        w)
            APP_DIR="$OPTARG"
        ;;
    esac
done

# For now, we assume all other arguments are for the container
# TODO consider adding a MAIN_APP_ARGS flag where the user can specify this
shift $((OPTIND - 1))
IMAGE_CLI="$@"

echo "image CLI"
echo $IMAGE_CLI

if [ "$IMAGE_NAME" == "" ]; then
    HELP="YES"
fi
if [ "$ACCOUNT_NAME" == "" ]; then
    HELP="YES"
fi
if [ "$PARTITION" == "" ]; then
    HELP="YES"
fi

if [ "$HELP" == "YES" ]; then
    echo "Usage : $0 <-w app WORKDIR directory > <-d docker tag> [-r container registry] [-h]"
    echo ""
    echo "-a account    : Account name to run job under "
    echo "-d tag        : docker tag of the image to pull, default is latest."
    echo "-g gpus       : number of gpus to request (default None)"
    echo "-h            : this help text"
    echo "-i image      : Container image to pull from registry"
    echo "-p partition  : partition requested for the job"
    echo "-r registry   : container registry to pull image"
    echo "-w directory  : WORKDIR directory of container image"
    exit 0
fi

# Assume the user is logged in and has credentials locally

# Assumption is server would contain full path to the registry
echo "Server is: $SERVER"
echo "Image is $IMAGE_NAME"
echo "DOCKER tag is $DOCKER_TAG"
echo "Account name to run under is $ACCOUNT_NAME"
echo "Partition to run job under is $PARTITION"

FULL_IMAGE_PATH=""

if [[ "${SERVER: -1}" != "/" ]]; then
    # Add trailing slash
    FULL_IMAGE_PATH="$SERVER/$IMAGE_NAME:$DOCKER_TAG"
else
    FULL_IMAGE_PATH=$SERVER$IMAGE_NAME:$DOCKER_TAG
fi

echo "Full image page is $FULL_IMAGE_PATH"

# Assumption is this is a docker image
# TODO support other image registries (e.g. singularity)
# TODO need to build the apptainer pull command from the CLI parameters
$DEBUG apptainer pull docker://${FULL_IMAGE_PATH}

SIF_IMAGE_NAME="${IMAGE_NAME}_${DOCKER_TAG}.sif"
echo "SIF Image Name: $SIF_IMAGE_NAME"

APPTAINER_EXTRAS=""
if [ "$APP_DIR" != "" ]; then
    APPTAINER_EXTRAS+="--cwd $APP_DIR"
fi

# Add mount points here for running the image
if [ "$BINDINGS" != "" ]; then
    if [ "$APPTAINER_EXTRAS" != "" ]; then
        APPTAINER_EXTRAS+=" $BINDINGS"
    else
        APPTAINER_EXTRAS+="$BINDINGS"
    fi
fi

# Run container image
# TODO we could add more configuration here, but since this is for testing, it might not be useful
# TODO we need to allow command line arguments that get passed to the container
#if [ "$APP_DIR" != "" ]; then
#    $DEBUG srun -A $ACCOUNT_NAME --partition=$PARTITION --time=00:05:00 --nodes=1 --mem=10g --ntasks-per-node=1 --pty apptainer run --cwd $APP_DIR $SIF_IMAGE_NAME
#else
#    $DEBUG srun -A $ACCOUNT_NAME --partition=$PARTITION --time=00:05:00 --nodes=1 --mem=10g --ntasks-per-node=1 --pty apptainer run $SIF_IMAGE_NAME
#fi

$DEBUG srun -A $ACCOUNT_NAME --partition=$PARTITION --time=00:05:00 --nodes=1 --mem=10g --ntasks-per-node=1 --gpus=$NUM_GPUS --pty apptainer run $APPTAINER_EXTRAS $SIF_IMAGE_NAME $IMAGE_CLI
