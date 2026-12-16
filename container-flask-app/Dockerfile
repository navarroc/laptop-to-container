# Build from the root of the repository, so the build scripts are in the build context:
#   docker build -t l2c-flask-app -f container-flask-app/Dockerfile .

FROM python:3.12-slim

# The build scripts use git to clone remote repositories
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    git \
    && rm -rf /var/lib/apt/lists/*

# The build scripts use the docker CLI and buildx. Only the client is installed, the
# docker daemon is provided by mounting the host's docker socket when running the container
COPY --from=docker:28-cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker:28-cli /usr/local/libexec/docker/cli-plugins/docker-buildx /usr/local/libexec/docker/cli-plugins/docker-buildx

# app.py runs the scripts using relative paths (e.g. ../create_docker.sh), so keep
# the same layout as the repository
WORKDIR /l2c/container-flask-app

COPY container-flask-app/requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY create_docker*.sh /l2c/
COPY template /l2c/template
COPY container-flask-app/app.py ./
COPY container-flask-app/templates ./templates

# Show the application output in the container logs right away
ENV PYTHONUNBUFFERED=1

EXPOSE 5000

# Use flask run instead of "python app.py", which turns on the interactive debugger
CMD ["flask", "--app", "app", "run", "--host", "0.0.0.0", "--port", "5000"]
