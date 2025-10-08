ARG BASE_IMAGE=nvidia/cuda:11.8.0-devel-ubuntu22.04
FROM $BASE_IMAGE
#FROM nvidia/cuda:12.2.0-devel-ubuntu22.04
#FROM nvidia/cuda:11.8.0-devel-ubuntu22.04
RUN echo "Building on ${BASE_IMAGE}"

RUN apt-get update && apt-get install -y \
    python3 \
    python3-pip \
    python3-venv \
    build-essential \
    git \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Create a Python virtual environment
RUN python3 -m venv /app/venv

# Add virtual environment to the path and specify CUDA Path
ENV PATH="/app/venv/bin:$PATH"
ENV LD_LIBRARY_PATH=/usr/local/cuda/lib64:${LD_LIBRARY_PATH}

# Copy the source code to the work directory
# Assumes the build context will set the path to copy from
COPY . /app

# Install dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Uncomment this for debugging images
#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]
