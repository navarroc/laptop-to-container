FROM python:3.10-slim-buster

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
