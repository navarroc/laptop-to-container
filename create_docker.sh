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

# Create the environment from the cleaned copy of the environment file, which the
# create script passes in as the "build-files" build context (the user's file is left as is)
COPY --from=build-files environment.yml /tmp/environment.yml
RUN CONDA_OVERRIDE_CUDA=${CUDA_VERSION} conda env create -f /tmp/environment.yml && \
    conda clean --all && \
    rm /tmp/environment.yml

# Add the generated run script, which activates the environment and runs the user's code
COPY --from=build-files run_tool.sh /app/run_tool.sh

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
python "{{ APP_MAIN }}" "$@"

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
        *)
            # getopts has already printed what was wrong (unknown option or missing value)
            BAD_OPTION=YES
              ;;
    esac
done

usage() {
    echo "Usage : $0 -s <source> -e <environment file> -m <python file> -d <image tag> [-a app directory] [-c cuda] [-p platform] [-r container registry] [-h]"
    echo ""
    echo "Required:"
    echo "-s source     : GIT repository URL (https://, ssh://, git://, file:// or git@host:org/repo) or local source folder"
    echo "-e envfile    : conda environment file name, relative to the app directory"
    echo "-m script     : python file with the main method, relative to the app directory"
    echo "-d tag        : docker tag for the image (e.g. my-tool:latest)"
    echo ""
    echo "Optional:"
    echo "-a directory  : sub-folder of the source that contains the app (default: the source root)"
    echo "-c cuda       : CUDA version to use"
    echo "-h            : this help text"
    echo "-p platform   : build platform (default ${PLATFORM})"
    echo "-r registry   : container registry to push image"
}

if [ "$HELP" == "YES" ]; then
    usage
    exit 0
fi

# The directory where the flask app is running, we'll need this later to copy some templates
SERVICE_DIR=$(pwd)

# Print an error and stop the script with a non-zero exit code, so callers can tell the build failed
fail() {
    echo "Error: $*" >&2
    exit 1
}

# Check the required options before doing any work, and list everything that is missing at once
MISSING=()
[[ -z "$GIT_URL" ]] && MISSING+=("-s (source repository or folder)")
[[ -z "$APP_ENV_FILE" ]] && MISSING+=("-e (environment file)")
[[ -z "$APP_MAIN" ]] && MISSING+=("-m (python file with the main method)")
[[ -z "$DOCKER_TAG" ]] && MISSING+=("-d (docker image tag)")
if [[ "$BAD_OPTION" == "YES" || ${#MISSING[@]} -gt 0 ]]; then
    for option in "${MISSING[@]}"; do
        echo "Error: missing required option $option" >&2
    done
    echo "" >&2
    usage >&2
    exit 1
fi

# Remote sources are URLs (https://, ssh://, git://, file://) or scp-style addresses such as git@github.com:org/repo.git.
# Anything else is treated as a local folder.
if [[ "$GIT_URL" =~ ^(https?|ssh|git|file):// || "$GIT_URL" =~ ^[^/]+@[^/:]+: ]]; then
    SOURCE_IS_REMOTE=true
else
    SOURCE_IS_REMOTE=false
    # Resolve a local folder to an absolute path now, because the script changes directory later.
    # This lets users pass relative paths such as "-s ." or "-s ../my-project".
    [[ -d "$GIT_URL" ]] || fail "Source folder '$GIT_URL' not found."
    LOCAL_SOURCE_PATH=$(cd "$GIT_URL" && pwd) || fail "Could not open source folder '$GIT_URL'."
fi

# Escape a value so it can be used as the replacement text in a sed "s|...|...|" command
sed_escape() {
    printf '%s' "$1" | sed -e 's/[\\|&]/\\&/g'
}

# Remove the temporary directory however the script exits (success, error or early exit)
cleanup() {
    if [[ -z "$TEMP_DIR" || ! -d "$TEMP_DIR" ]]; then
        return
    fi
    if [[ "$CLEANUP" == "true" ]]; then
        echo "Removing temporary directory $TEMP_DIR"
        rm -rf "$TEMP_DIR"
    else
        echo "Not cleaning up temporary folder. You can find the temporary files in $TEMP_DIR"
    fi
}
trap cleanup EXIT

# Create a temporary directory and store its path in a variable
TEMP_DIR=$(mktemp -d) || fail "Could not create a temporary directory."

# Clone the repository into the temporary folder
cd "$TEMP_DIR" || fail "Could not change to temporary directory '$TEMP_DIR'."

if [[ "$SOURCE_IS_REMOTE" == "true" ]]; then
  echo "Build from remote repository"
  # Clone into a fixed folder name so the location doesn't depend on how the URL is written
  PROJECT_PATH="$TEMP_DIR/source"
  git clone "$GIT_URL" "$PROJECT_PATH" || fail "Could not clone repository '$GIT_URL'."
else
  echo "Building from local source folder"
  PROJECT_PATH="$LOCAL_SOURCE_PATH"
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

[[ -d "$APP_DIR_PATH" ]] || fail "App directory '$APP_DIR_PATH' not found. Check the -a option."

# The python file is run from the app directory inside the container, so it must be inside that directory
[[ -f "${APP_DIR_PATH}${APP_MAIN}" ]] || fail "Python file '${APP_DIR_PATH}${APP_MAIN}' not found. The -m option should be relative to the app directory."

# Get Environment file
ENV_FILE_PATH="${APP_DIR_PATH}${APP_ENV_FILE}"


if [[ ! -f "$ENV_FILE_PATH" ]]; then
    fail "Environment file '$ENV_FILE_PATH' not found."
else
    echo "Cleaning environment file"
    # Remove platform-specific conda build strings (e.g. "- numpy=1.26.4=py311h64a7726_0" -> "- numpy=1.26.4").
    # Only lines of the form "- name=version=build" are changed, so pip pins such as "torch==2.1.0"
    # and version ranges such as "pandas>=2.0,<=2.2" are left alone.
    # The cleaned copy is written to the temporary build-files folder (along with the generated run_tool.sh)
    # and passed to the docker build as a separate build context, so the user's folder is never modified.
    # (Avoids "sed -i", which works differently in GNU sed (Linux) and BSD sed (macOS).)
    BUILD_FILES_DIR="$TEMP_DIR/build-files"
    mkdir -p "$BUILD_FILES_DIR"
    if ! sed -E 's/^([[:space:]]*-[[:space:]]*[^=<>!~[:space:]]+=[^=<>!~[:space:]]+)=[^=[:space:]]+[[:space:]]*$/\1/' \
        "$ENV_FILE_PATH" > "$BUILD_FILES_DIR/environment.yml"; then
        echo "Error: Could not clean environment file '$ENV_FILE_PATH'."
        exit 1
    fi
fi

# Find the name of the environment. Handles quoted names (name: "my-env"), trailing comments
# (name: my-env  # comment) and Windows line endings.
APP_ENV_NAME=$(sed -n -E "/^name:/{s/^name:[[:space:]]*//; s/[[:space:]]+#.*$//; s/[[:space:]]+$//; s/^[\"'](.*)[\"']$/\1/; p;}" \
    "$BUILD_FILES_DIR/environment.yml" | head -n 1)

# Check that a usable name was found, since run_tool.sh needs it to activate the environment
if [[ -z "$APP_ENV_NAME" ]]; then
    fail "Could not find a 'name:' entry in '$ENV_FILE_PATH'. Add a line such as 'name: my-env' to the file."
fi
if [[ ! "$APP_ENV_NAME" =~ ^[A-Za-z0-9._-]+$ ]]; then
    fail "Environment name '$APP_ENV_NAME' in '$ENV_FILE_PATH' should only use letters, numbers, '.', '_' and '-'."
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
# Fill in the template while writing it, which avoids "sed -i" (not portable between Linux and macOS)
# It is written to the temporary build-files folder (not the user's source folder) and the
# Dockerfile copies it into the image from the "build-files" build context
# Values are escaped so characters such as "|" or "&" in a file name don't break the substitution
conda_run_script | sed -e "s|{{ APP_ENVIRONMENT }}|$(sed_escape "$APP_ENV_NAME")|g" \
    -e "s|{{ APP_MAIN }}|$(sed_escape "$APP_MAIN_PATH")|g" > "$BUILD_FILES_DIR/run_tool.sh"

# Make the run script executable (COPY keeps the file's permissions)
chmod +x "$BUILD_FILES_DIR/run_tool.sh"

# Build platform
echo "Building for $PLATFORM"

# Build the docker image
if [[ ! -z "$CUDA_VERSION" ]]; then
    echo "The CUDA Version to build with is $CUDA_VERSION"
    if [ "$PLATFORM" == "linux/amd64" ]; then
        ${DEBUG} docker build --no-cache --progress=plain -t "$DOCKER_TAG" --build-arg CUDA_VERSION="${CUDA_VERSION}" --build-context build-files="$BUILD_FILES_DIR" -f Dockerfile "$APP_DIR_PATH"
    else
        ${DEBUG} docker buildx build --no-cache --platform "$PLATFORM" --load --progress=plain -t "$DOCKER_TAG" --build-arg CUDA_VERSION="${CUDA_VERSION}" --build-context build-files="$BUILD_FILES_DIR" -f Dockerfile "$APP_DIR_PATH"
    fi
else
    if [ "$PLATFORM" == "linux/amd64" ]; then
        ${DEBUG} docker build --no-cache --progress=plain -t "$DOCKER_TAG" --build-context build-files="$BUILD_FILES_DIR" -f Dockerfile "$APP_DIR_PATH"
    else
        ${DEBUG} docker buildx build --no-cache --platform "$PLATFORM" --load --progress=plain -t "$DOCKER_TAG" --build-context build-files="$BUILD_FILES_DIR" -f Dockerfile "$APP_DIR_PATH"
    fi
fi
# The exit status of the if/else above is the exit status of the docker build that ran.
# Stop here if it failed, so an older image with the same tag is never pushed.
BUILD_STATUS=$?
if [[ $BUILD_STATUS -ne 0 ]]; then
    fail "Docker build failed (exit code $BUILD_STATUS). The image was not pushed."
fi

if [[ ! -z "$SERVER" ]]; then

    # Update the image tag before pushing the image to the server
    ${DEBUG} docker tag "$DOCKER_TAG" "${SERVER}/$DOCKER_TAG" || fail "Could not tag image '$DOCKER_TAG' as '${SERVER}/$DOCKER_TAG'."

    # Login to image registry
    ${DEBUG} docker login "$SERVER" || fail "Could not log in to registry '$SERVER'. The image was not pushed."

    # Push image to registry
    ${DEBUG} docker push "${SERVER}/$DOCKER_TAG" || fail "Could not push image '${SERVER}/$DOCKER_TAG'."
else
    echo "No container registry specified, skipping publication step"
fi

# The temporary directory is removed by the cleanup function when the script exits

