FROM continuumio/miniconda3:latest

ARG CUDA_VERSION="12.2"

WORKDIR /app

# TODO - the files here would get injected by the script
COPY . /app

RUN CONDA_OVERRIDE_CUDA=$CUDA_VERSION conda env create -f /app/environment.yml && \
    conda clean --all && \
    rm /app/environment.yml

# Use this for debugging images
#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]
