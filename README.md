# Laptop to Container

This project contains a set of bash scripts for containerizing existing python projects.

## Overview

Laptop to Container is a set of bash scripts for containerizing exising python projects without having to write your
own Dockerfile.

## Prerequisites

- Docker Engine

## Running the Scripts

### Building with Conda

```bash

./create_docker.sh -a example-1 -d l2c/example-1 -e environment.yml -m example1.py

```

| Parameter | Description                                                 | Default |
|-----------|-------------------------------------------------------------|---------|
| `-a`      | Path to the source code folder                              | `N/A`   |
| `-c`      | CUDA version to use                                         | `11.8`  |
| `-d`      | Tag for generated docker image                              | `N/A`   |
| `-e`      | Name of the environment yaml file in the source code folder | `N/A`   |
| `-h`      | Print help                                                  | `N/A`   |
| `-m`      | Python file containing the main method                      | `N/A`   |
| `-r`      | Registry to public the container image                      | `None`  |

To run the image, do the following:

```
docker run -it l2c/example-1
```

### Building with Pip/CUDA

```bash

./create_docker_cuda.sh -a example-8 -d l2c/example-8 -e requirements.txt -m example8.py -c 11.8

```

| Parameter | Description                                                                        | Default |
|-----------|------------------------------------------------------------------------------------|---------|
| `-a`      | Path to the source code folder                                                     | `N/A`   |
| `-c`      | CUDA version to use                                                                | `11.8`  |
| `-d`      | Tag for generated docker image                                                     | `N/A`   |
| `-e`      | Name of the pip environment file in the source code folder (e.g. requirements.txt) | `N/A`   |
| `-h`      | Print help                                                                         | `N/A`   |
| `-m`      | Python file containing the main method                                             | `N/A`   |
| `-r`      | Registry to public the container image                                             | `None`  |

To run the image, do the following:

```
docker run -it l2c/example-8
```

### Building with Pip

This is a ML example using LinearRegression that doesn't need CUDA.

```bash

./create_docker_pip.sh -a example-6 -d l2c/example-6 -e requirements.txt -m example6.py

```

| Parameter | Description                                                                        | Default |
|-----------|------------------------------------------------------------------------------------|---------|
| `-a`      | Path to the source code folder                                                     | `N/A`   |
| `-d`      | Tag for generated docker image                                                     | `N/A`   |
| `-e`      | Name of the pip environment file in the source code folder (e.g. requirements.txt) | `N/A`   |
| `-h`      | Print help                                                                         | `N/A`   |
| `-m`      | Python file containing the main method                                             | `N/A`   |
| `-r`      | Registry to public the container image                                             | `None`  |

To run the image, do the following:

```
docker run -it l2c/example-6
```
