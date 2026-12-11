#!/bin/bash

pip_docker_template() {
cat <<'EOF'
FROM python:{{ PYTHON_VERSION }}-slim

WORKDIR /app

# Create a Python virtual environment
RUN python3 -m venv /app/venv

# Add virtual environment to the path and specify CUDA Path
ENV PATH="/app/venv/bin:$PATH"

# Copy the source code to the work directory
# Assumes the build context will set the path to copy from
COPY . /app

# Install dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Uncomment this for debugging images
#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]
EOF
}

pip_run_script() {
cat <<'EOF'
#!/bin/bash

echo "Running the script"

# Run script with all parameters passed from the command line
# TODO - inject this from the script
python {{ APP_MAIN }} "$@"
EOF
}

# Adds a .dockerignore to handle projects that use a flat structure, but have multiple folders, it can confuse
# pip install in these cases if the pyproject.toml doesn't define the structure. If a build fails, try using this
# with flag --add-docker-ignore. It will attempt to ignore /data folders which might be present - the better
# solution is to fix the package structure
docker_ignore_template() {
cat <<'EOF'
/data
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

# Platform to build, default is linux/amd64
PLATFORM="linux/amd64"

# Assumes it contains project name/path for when we push to an image registry
DOCKER_TAG=""

SERVER=""
GIT_URL=""

# Users can override this by specifying it as an argument
MIN_PYTHON="3.10"

# Users can optionally try to add a .dockerignore if builds fail because of
# flat structured files with multiple folders - it confuses the pip build
ADD_DOCKER_IGNORE=false

while getopts "a:d:e:f:him:p:r:s:" opt; do
    case $opt in
        a)
            APP_DIR="$OPTARG"
	          ;;
        d)
            DOCKER_TAG="$OPTARG"
	          ;;
        e)
            APP_ENV_FILE="$OPTARG"
	          ;;
        f)
            MIN_PYTHON="$OPTARG"
	          ;;
        h)
            HELP=YES
	          ;;
        i)
            ADD_DOCKER_IGNORE=true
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
    echo "-d tag        : docker tag for the image."
    echo "-e envfile    : environment file name"
    echo "-f python     : python version to use (default ${MIN_PYTHON})"
    echo "-h            : this help text"
    echo "-i            : add .dockerignore to fix build issues"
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
  # Move into the git project location
  cd $GIT_FOLDER
else
  echo "Build from local source folder"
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
    echo "set app dir path to git director"
    APP_DIR_PATH="$PROJECT_PATH/"
fi

# Get Environment file
ENV_FILE_PATH="${APP_DIR_PATH}${APP_ENV_FILE}"

if [[ ! -f "$ENV_FILE_PATH" ]]; then
    echo "Error: Environment file '$ENV_FILE_PATH' not found."
    exit 1
fi

echo "Using the follow script parameters"
echo "The source directory to build is: $APP_DIR_PATH"
echo "The name and path to the python executable inside the source directory is: $APP_MAIN"
echo "The image tag to use for the docker image is: $DOCKER_TAG"
echo "The server to push the final container is: $SERVER"

APP_MAIN_PATH="./$APP_MAIN"

# Copy the template to a Dockerfile - if a pyproject.toml, try to find required python
# TODO - more can be done here to make this more flexible
# TODO We should make the python variable in the template replaceable
pip_docker_template > Dockerfile

# This is an attempt to fix projects that use a flat structure, but have multiple folders at the root
# This can confuse pip when building - ideally the project is fixed, but this attempts a workaround
if $ADD_DOCKER_IGNORE; then
  if [-f ".dockerignore"]; then
    echo ".dockerignore already exists, don't overwrite it."
  else
    echo "Adding .dockerignore"
    docker_ignore_template > .dockerignore
  fi
fi

if [[ "$APP_ENV_FILE" == *.toml ]]; then
    PYTHON_REQ=$(grep -E '^requires-python' pyproject.toml \
      | sed -E 's/.*= *"(.*)"/\1/')

    MIN_PYTHON=$(echo "$PYTHON_REQ" | sed -E 's/.*>=([0-9]+\.[0-9]+).*/\1/')
    #cp "${SERVICE_DIR}/template/Dockerfile-pip${min_python}.tpl" Dockerfile
    sed -r -i 's/-r requirements\.txt/./g' Dockerfile
fi

# Add minimum python to Dockerfile
sed -i -e "s|{{ PYTHON_VERSION }}|$MIN_PYTHON|g" Dockerfile

# TODO - if the source is local, we are copying the run_tool.sh script into
# the location - this could be done differently so we aren't altering the location

# Create and update the run script with user specified parameters about their application
# The run script manages activating the environment in the container
# This will pass in all command line arguments to the tool
pip_run_script > ${APP_DIR_PATH}run_tool.sh
sed -i -e "s|{{ APP_MAIN }}|$APP_MAIN_PATH|g" ${APP_DIR_PATH}run_tool.sh

# Make the run script executable
chmod +x ${APP_DIR_PATH}run_tool.sh

# Build platform
echo "Building for $PLATFORM"

# Build the docker image
if [ "$PLATFORM" == "linux/amd64" ]; then
    ${DEBUG} docker build --no-cache --progress=plain -t $DOCKER_TAG -f Dockerfile $APP_DIR_PATH
else
    # Assumption is a buildx server is already setup and ready
    export DOCKER_CLI_EXPERIMENTAL=enabled
    ${DEBUG} docker buildx build --platform $PLATFORM --load --no-cache --progress=plain -t $DOCKER_TAG -f Dockerfile $APP_DIR_PATH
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

