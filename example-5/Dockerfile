FROM continuumio/miniconda3:latest

WORKDIR /app

# TODO - the files here would get injected by the script
COPY . /app

# When this generates, we will need to get the environment name from tne environment.yml file

RUN echo "Building with CUDA version ${CUDA_VERSION}"

RUN CONDA_OVERRIDE_CUDA="11.8" conda env create -f /app/environment.yml && \
    conda clean --all && \
    rm /app/environment.yml

# Use this for debugging images
#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]
