FROM continuumio/miniconda3:latest

WORKDIR /app

# TODO - the files here would get injected by the script
#COPY run_tool.sh example2.py environment.yml /app
COPY . /app

# When this generates, we will need to get the environment name from tne environment.yml file
RUN conda env create -f /app/environment.yml && \
    conda clean --all && \
    rm /app/environment.yml

# Set this for debugging
#CMD ["tail", "-f", "/dev/null"]

# Set default command to run when the container starts
ENTRYPOINT ["./run_tool.sh"]
