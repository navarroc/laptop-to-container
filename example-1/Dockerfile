FROM continuumio/miniconda3:latest

WORKDIR /app

# TODO - the files here would get injected by the script
COPY run_tool.sh example1.py environment.yml /app

# When this generates, we will need to get the environment name from tne environment.yml file
RUN conda env create -f /app/environment.yml && \
    conda clean --all && \
    rm /app/environment.yml

# TODO do we need this? It doesn't seem to make a difference
#ENV PATH="/opt/conda/envs/l2c-example-1/bin:$PATH"

# Set this for debugging images
#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]
