#!/bin/bash

conda_docker_template() {
cat <<'EOF'
FROM continuumio/miniconda3:latest

WORKDIR /app

# Copy the source code to the work directory
# Assumes the build context will set the path to copy from
COPY . /app

# Specify the CUDA Version to use
ARG CUDA_VERSION="11.8"
ENV CONDA_OVERRIDE_CUDA=${CUDA_VERSION}

RUN echo "Building with CUDA version $CUDA_VERSION"

# Create the environment based on the environment.yml file
RUN CONDA_OVERRIDE_CUDA=${CUDA_VERSION} conda env create -f /app/environment.yml && \
    conda clean --all && \
    rm /app/environment.yml

# Uncomment this for debugging images
#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]

EOF
}

conda_run_script() {
cat <<'EOF'
#!/bin/bash

echo "Activate environment and run script"

# Activate pyincore environment
source /opt/conda/etc/profile.d/conda.sh

# Activate environment specified by the user
conda activate {{ APP_ENVIRONMENT }}

# Run script with all parameters passed from the command line
python {{ APP_MAIN }} "$@"

EOF
}

# Set docker build settings
export DOCKER_BUILDKIT=1

# use DEBUG=echo ./create_docker.sh to print all commands
export DEBUG=${DEBUG:-""}

# By default, temporary files are removed. Set cleanup to false to prevent removing the temporary build directory
CLEANUP="${CLEANUP:-true}"

# TODO add more documentation
APP_DIR=""
APP_MAIN=""
APP_ENV_FILE=""

PLATFORM="linux/amd64"

# Assumes it contains project name/path for when we push to an image registry
DOCKER_TAG=""
CUDA_VERSION=""

SERVER=""
GIT_URL=""

while getopts "a:c:d:e:hm:p:r:s:" opt; do
    case $opt in
        a)
            APP_DIR="$OPTARG"
	          ;;
        c)
            CUDA_VERSION="$OPTARG"
	          ;;
        d)
            DOCKER_TAG="$OPTARG"
	          ;;
        e)
            APP_ENV_FILE="$OPTARG"
	          ;;
        h)
            HELP=YES
	          ;;
        m)
            APP_MAIN="$OPTARG"
	          ;;
        p)
            PLATFORM="$OPTARG"
	          ;;
        r)
            SERVER="$OPTARG"
	          ;;
        s)
            GIT_URL="$OPTARG"
              ;;
    esac
done

if [ "$HELP" == "YES" ]; then
    echo "Usage : $0 <-a app directory > <-d docker tag> <-e environment file> [-m python executable] [-r container registry] [-h]"
    echo ""
    echo "app directory : location of the source code"
    echo "-a directory  : directory of the source code"
    echo "-c cuda       : CUDA version to use"
    echo "-d tag        : docker tag for the image."
    echo "-e envfile    : environment file name"
    echo "-h            : this help text"
    echo "-m script     : python executable file"
    echo "-p platform   : build platform (default ${PLATFORM})"
    echo "-r registry   : container registry to push image"
    echo "-s repository : URL to the source code repository"
    exit 0
fi

# The directory where the flask app is running, we'll need this later to copy some templates
SERVICE_DIR=$(pwd)

# Create a temporary directory and store its path in a variable
TEMP_DIR=$(mktemp -d)

# Clone the repository into the temporary folder
cd $TEMP_DIR

if [[ $GIT_URL == http* ]]; then
  echo "Build from remote repository"
  git clone $GIT_URL

  # Find the location of the git project
  GIT_FOLDER=$(basename -s .git "$GIT_URL")
  PROJECT_PATH="$TEMP_DIR/$GIT_FOLDER"

  cd $GIT_FOLDER
else
  echo "Building from local source folder"
  PROJECT_PATH=$GIT_URL
fi

#DOCKER_FILE="Dockerfile"
APP_DIR_PATH=""

if [[ ! -z "$APP_DIR" ]]; then
    # Check if the path ends in a slash
    if [[ "${APP_DIR: -1}" != "/" ]]; then
        APP_DIR_PATH="$PROJECT_PATH/$APP_DIR/"
    else
	      APP_DIR_PATH="$PROJECT_PATH/$APP_DIR"
    fi
else
    echo "set app dir path to git directory"
    APP_DIR_PATH="$PROJECT_PATH/"
fi

# Get Environment file
ENV_FILE_PATH="${APP_DIR_PATH}${APP_ENV_FILE}"


if [[ ! -f "$ENV_FILE_PATH" ]]; then
    echo "Error: Environment file '$ENV_FILE_PATH' not found."
    exit 1
else
    # TODO we could create a new file and pass that in for the docker build instead of altering the original in place
    echo "Cleaning environment file"
    sed -E -i 's/^([^=]*=[^=]*)=.*$/\1/' $ENV_FILE_PATH
fi

# Find the name of the environment
APP_ENV_NAME=$(grep "^name:" "$ENV_FILE_PATH" | awk '{print $2}')

# Check that a name was found
if [[ -z "$APP_ENV_NAME" ]]; then
    echo "Error: Could not find 'name' attribute in '$ENV_FILE_PATH'."
fi

echo "Using the follow script parameters"
echo "The source directory to build is: $APP_DIR_PATH"
echo "The name and path to the python executable inside the source directory is: $APP_MAIN"
echo "The environment name to activate is: $APP_ENV_NAME"
echo "The image tag to use for the docker image is: $DOCKER_TAG"
echo "The server to push the final container is: $SERVER"

APP_MAIN_PATH="./$APP_MAIN"

# Generate the Dockerfile from the template
# Nothing needs to be updated since the build context will be the APP_DIR the user sets
conda_docker_template > Dockerfile


# Create and update the run script with user specified parameters about their application
# The run script manages activating the environment in the container
# This will pass in all command line arguments from the container to the tool
conda_run_script > ${APP_DIR_PATH}run_tool.sh
sed -i -e "s|{{ APP_ENVIRONMENT }}|$APP_ENV_NAME|g" \
    -i -e "s|{{ APP_MAIN }}|$APP_MAIN_PATH|g" ${APP_DIR_PATH}run_tool.sh

# Make the run script executable
chmod +x ${APP_DIR_PATH}run_tool.sh

# Build platform
echo "Building for $PLATFORM"

# Build the docker image
if [[ ! -z "$CUDA_VERSION" ]]; then
    echo "The CUDA Version to build with is $CUDA_VERSION"
    if [ "$PLATFORM" == "linux/amd64" ]; then
        ${DEBUG} docker build --no-cache --progress=plain -t $DOCKER_TAG --build-arg CUDA_VERSION="${CUDA_VERSION}" -f Dockerfile $APP_DIR_PATH
    else
        ${DEBUG} docker buildx build --no-cache --platform $PLATFORM --load --progress=plain -t $DOCKER_TAG --build-arg CUDA_VERSION="${CUDA_VERSION}" -f Dockerfile $APP_DIR_PATH
    fi
else
    if [ "$PLATFORM" == "linux/amd64" ]; then
        ${DEBUG} docker build --no-cache --progress=plain -t $DOCKER_TAG -f Dockerfile $APP_DIR_PATH
    else
        ${DEBUG} docker buildx build --no-cache --platform $PLATFORM --load --progress=plain -t $DOCKER_TAG -f Dockerfile $APP_DIR_PATH
    fi
fi

if [[ ! -z "$SERVER" ]]; then

    # Update the image tag before pushing the image to the server
    ${DEBUG} docker tag $DOCKER_TAG ${SERVER}/$DOCKER_TAG

    # Login to image registry
    ${DEBUG} docker login $SERVER

    # Push image to registry
    ${DEBUG} docker push ${SERVER}/$DOCKER_TAG
else
    echo "No container registry specified, skipping publication step"
fi

# Clean up temporary directory
if [[ "$CLEANUP" == "true" ]]; then
  echo "Removing temporary directory $TEMP_DIR"
  rm -rf $TEMP_DIR
else
  echo "Not cleaning up temporary folder. You can find the temporary files in $TEMP_DIR"
fi

