#!/bin/bash

r_docker_template() {
cat <<'EOF'
# 1. TODO - replace this with what the lock file has
FROM rocker/r-ver:{{ R_VERSION }}

# 2. Install system dependencies - TODO - this might need updating to make it more general
RUN apt-get update && apt-get install -y \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

# 3. Create a directory for your app
RUN mkdir /app
WORKDIR /app

# 4. Install R packages
COPY renv.lock renv.lock
# TODO - if the user wants to use renv.lock to restore, we can inject this in place of R_PACKAGES
#RUN R -e "install.packages(c('renv'), repos='https://cloud.r-project.org/'); renv::restore()"

# TODO - remove later after testing is finished
#RUN R -e "install.packages(c('caret', 'randomForest'), repos='https://cloud.r-project.org/')"
RUN R -e "{{ R_PACKAGES }}"

# This doesn't work for arm64, need to test for amd64
#RUN R -e "{{ R_PACKAGES }}; renv::restore()"

# 5. Copy your script into the container
COPY . /app

# 6. Run the script when the container starts
ENTRYPOINT ["./run_tool.sh"]

EOF
}

r_run_script() {
cat <<'EOF'
#!/bin/bash

echo "Running the script"

# Run script with all parameters passed from the command line
# TODO - inject this from the script
Rscript {{ APP_MAIN }} "$@"
EOF
}

# Set docker build settings
export DOCKER_BUILDKIT=1

# use DEBUG=echo ./create_docker.sh to print all commands
export DEBUG=${DEBUG:-""}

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

RESTORE_ENV=false

# Users can optionally try to add a .dockerignore if builds fail because of
# flat structured files with multiple folders - it confuses the pip build
ADD_DOCKER_IGNORE=false

while getopts "a:d:e:him:p:r:s:u" opt; do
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
        u)
            RESTORE_ENV=true
	          ;;
    esac
done

if [ "$HELP" == "YES" ]; then
    echo "Usage : $0 <-a app directory > <-d docker tag> <-e environment file> [-m R executable] [-r container registry] [-h]"
    echo ""
    echo "app directory : location of the source code"
    echo "-a directory  : directory of the source code"
    echo "-d tag        : docker tag for the image."
    echo "-e envfile    : environment file name"
    echo "-h            : this help text"
    echo "-i            : add .dockerignore to fix build issues"
    echo "-m script     : R executable file"
    echo "-p platform   : build platform (default ${PLATFORM})"
    echo "-r registry   : container registry to push image"
    echo "-s git url    : source code location"
    echo "-u            : restore environment from lock file"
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
echo "The name and path to the R executable inside the source directory is: $APP_MAIN"
echo "The image tag to use for the docker image is: $DOCKER_TAG"
echo "The server to push the final container is: $SERVER"

APP_MAIN_PATH="./$APP_MAIN"

# Copy the template to a Dockerfile
# TODO - more can be done here to make this more flexible
# TODO We should make the R version in the template replaceable
r_docker_template > Dockerfile

MIN_R_VERSION=$(grep -A2 '"R"' ${APP_DIR_PATH}renv.lock | grep '"Version"' | sed -E 's/.*"Version": ?"([^"]+)".*/\1/')

# Add R version to Dockerfile
sed -i -e "s|{{ R_VERSION }}|$MIN_R_VERSION|g" Dockerfile

# TODO - when we add a flag to use the renv.lock, we will need to update this to inject the following:
# renv.lock restore hasn't been as successful so far with arm64
# R_LIBRARIES="install.packages(c('renv'), repos='https://cloud.r-project.org/'); renv::restore()"

# Add R packages to Dockerfile

R_LIBRARIES=$(grep -rE "^[^#]*library\(([^)]+)\)" ${APP_DIR_PATH} --include="*.R" | \
sed -E 's/.*library\(([^)]+)\).*/\1/' | \
sed "s/['\"]//g" | sort | uniq | \
awk 'BEGIN {printf "install.packages(c("} {printf (NR==1 ? "" : ", ") "\047" $0 "\047"} END {print "))"}')

echo "what should be installed?"
echo $R_LIBRARIES

if $RESTORE_ENV; then
  if [ -f "$ENV_FILE_PATH" ]; then
    # Use the renv.lock to restore the environment
    echo "restore environment from lock file"
    R_LIBRARIES="install.packages(c('renv'), repos='https://cloud.r-project.org/'); renv::restore()"
  fi
fi

sed -i -e "s|{{ R_PACKAGES }}|$R_LIBRARIES|g" Dockerfile

# Create and update the run script with user specified parameters about their application
# The run script manages activating the environment in the container
# This will pass in all command line arguments to the tool
r_run_script > ${APP_DIR_PATH}run_tool.sh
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
echo "Removing temporary directory $TEMP_DIR"
rm -rf $TEMP_DIR
