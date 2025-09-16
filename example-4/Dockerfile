FROM continuumio/miniconda3:latest

WORKDIR /app

# TODO - the files here would get injected by the script
#COPY run_tool.sh example4.py environment.yml /app
COPY . /app

# TODO allow CUDA version from environment

# When this generates, we will need to get the environment name from tne environment.yml file
RUN CONDA_OVERRIDE_CUDA="11.8" conda env create -f /app/environment.yml && \
    conda clean --all && \
    rm /app/environment.yml

#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]
