# Laptop to Container

This repository contains a set of bash scripts for helping users containerize existing python and R projects and to
run them on the different Campus systems - currently IL Campus Cluster, Delta and Delta AI. 

## Overview

In order to use the scripts to containerize your project, you will first need to make sure you have the necessary
software installed described in the next section. The run scripts don't require this since they will be ran on
the different campus systems. Below you will find examples both of containerizing some example projects and running
them on the different Campus systems. 

## Prerequisites

- Docker Engine with multiplatform builder (Docker 23 or newer, or Docker Desktop, since create_docker.sh uses
  `--build-context`)

You can check which platforms you can build by running the following command:

```
docker buildx ls
```

If everything looks good in terms of platforms you want to build, run the following
command:

```
docker buildx inspect --bootstrap
```

You can now use the scripts for building containers for different platforms. If you didn't see the platform you
want to build, run the following command:

```
docker run --privileged --rm tonistiigi/binfmt --install all
```

After running that command, run the --bootstrap command and you're all set.

## Running the Container Build Scripts

### Building with Conda

The create_docker.sh script is used for building containers for python projects that use Conda. The inputs to this 
script are described below:

| Parameter | Description                                                                                  | Required | Default         |
|-----------|----------------------------------------------------------------------------------------------|----------|-----------------|
| `-s`      | GIT repository URL or local source folder (see below)                                        | Yes      | `N/A`           |
| `-e`      | Name of the conda environment yaml file, relative to the app folder                         | Yes      | `N/A`           |
| `-m`      | Python file containing the main method, relative to the app folder                          | Yes      | `N/A`           |
| `-d`      | Name and tag for the generated docker image, e.g. `l2c-example-1:amd64`                      | Yes      | `N/A`           |
| `-a`      | Sub-folder of the source that contains the app                                               | No       | the source root |
| `-c`      | CUDA version to use                                                                          | No       | `11.8`          |
| `-p`      | Build platform                                                                               | No       | `linux/amd64`   |
| `-r`      | Registry to publish the container image                                                      | No       | `None`          |
| `-h`      | Print help                                                                                   | No       | `N/A`           |

Notes on the inputs:

- `-s` accepts a local folder, which can be a relative path such as `.` or `../my-project`, or a GIT repository
  address starting with `https://`, `ssh://`, `git://` or `file://`, or an SSH address such as
  `git@github.com:org/repo.git`. A remote repository is cloned into a temporary folder.
- The "app folder" is the `-s` folder, or the `-a` sub-folder inside it when `-a` is given. The script checks that the
  app folder, the `-e` environment file and the `-m` python file all exist before building.
- The environment file must have a `name:` entry, such as `name: my-env`, using only letters, numbers, `.`, `_` and `-`.
  The container activates that environment before running your python file.
- Your project folder is not modified. The script removes platform-specific build strings from a copy of the
  environment file (for example `numpy=1.26.4=py311h64a7726_0` becomes `numpy=1.26.4`, while pip pins such as
  `torch==2.1.0` are kept), and generates the `run_tool.sh` start-up script in a temporary folder. Both are added to
  the image during the build.
- The script exits with a non-zero exit code if any step fails. If the docker build fails, nothing is pushed to the
  registry.

To try this out, you can follow any of the examples below. We'll show how you can build from both local source as well
as a remote GIT repository. The local source examples assume you have cloned the
[l2c-examples](https://github.com/navarroc/l2c-examples) repository; replace `/path/to/l2c-examples` with the location
of your clone.

There are two ways to build from local source using the create_docker.sh script. The first example shows how you can give the full path to 
where the source code is located. If you do that, all other inputs should be relative to that location. The second example 
shows how you can provide the root of the source folder and the "-a" option tells us which sub-folder. This can be 
useful if you have a monorepo with several projects. 

Using example-1, here is how we can specify the full path to the project we want to build:
```bash
./create_docker.sh -d l2c-example-1:arm64 -e environment.yml -p linux/arm64 -m example1.py -s /path/to/l2c-examples/example-1
```

This tells the script that the source code is located in /path/to/l2c-examples/example-1 and all other inputs like the environment.yaml
and the example1.py file will be found relative to that full path. 

Alternatively, we could have passed the path to the parent folder since we have multiple examples in l2c-examples. The next example shows how
you can specify full path to the root folder of the project we want to build:
```bash
./create_docker.sh -a example-1 -d l2c-example-1:arm64 -e environment.yml -p linux/arm64 -m example1.py -s /path/to/l2c-examples
```

In this case, we left off "example-1" from the source repository path. The script will automatically append the example-1 to the source path
when looking for all other inputs, such as the environment.yml. 

Finally, here is how we can build example-1 by specifying the GIT URL:
```bash
./create_docker.sh -a example-1 -d l2c-example-1:arm64 -e environment.yml -p linux/arm64 -m example1.py -s https://github.com/navarroc/l2c-examples
```

To run any of the l2c-example-1 images, do the following:

```
docker run -it l2c-example-1:arm64
```

Note - if you don't have an arm64 system, build for linux/amd64 and re-run the example.

Example-2 from local source:
```bash
./create_docker.sh -a example-2 -d l2c-example-2:amd64 -p linux/amd64 -e environment.yml -m example2.py -s /path/to/l2c-examples
```

Example-2 from remote git source:
```bash
./create_docker.sh -a example-2 -d l2c-example-2:amd64 -e environment.yml -p linux/amd64 -m example2.py -s https://github.com/navarroc/l2c-examples
```

Example-3 from local source:
```bash
./create_docker.sh -a example-3 -d l2c-example-3:amd64 -p linux/amd64 -e environment.yml -m example3.py -s /path/to/l2c-examples
```

Example-3 from remote git source:
```bash
./create_docker.sh -a example-3 -d l2c-example-3:amd64 -p linux/amd64 -e environment.yml -m example3.py -s https://github.com/navarroc/l2c-examples
```

Example-4 is deprecated since it is a duplicate of example-3 and is no longer needed.

Example-5 From local source:
```bash
./create_docker.sh -a example-5 -d l2c-example-5:amd64 -e environment.yml -m neural_style/neural_style.py  -s /path/to/l2c-examples
```
From remote git source:
```bash
./create_docker.sh -a example-5 -d l2c-example-5:amd64 -e environment.yml -m neural_style/neural_style.py  -s https://github.com/navarroc/l2c-examples 
```

In the next secction, we'll cover building with Pip/CUDA using the NVIDIA image.


### Building with Pip/CUDA

```bash
./create_docker_cuda.sh -a example-8 -d l2c/example-8 -e requirements.txt -m example8.py -p linux/arm64 -c 11.8
```
```bash
./create_docker_cuda.sh -a example-9 -d l2c/example-9 -e requirements.txt -m neural_style/neural_style.p -c 11.8
```

| Parameter | Description                                                                        | Default       |
|-----------|------------------------------------------------------------------------------------|---------------|
| `-a`      | Path to the source code folder in the repository                                   | `N/A`         |
| `-c`      | CUDA version to use                                                                | `11.8`        |
| `-d`      | Tag for generated docker image                                                     | `latest`      |
| `-e`      | Name of the pip environment file in the source code folder (e.g. requirements.txt) | `N/A`         |
| `-h`      | Print help                                                                         | `N/A`         |
| `-m`      | Python file containing the main method                                             | `N/A`         |
| `-p`      | Build platform                                                                     | `linux/amd64` |
| `-r`      | Registry to publish the container image                                            | `None`        |

To run the image, do the following:

```
docker run -it l2c/example-8
```

In the next section, we'll cover how to build some examples with Pip.

### Building with Pip

The create_docker_pip.sh script is used for building containers for python projects that use Pip and a requirements.txt. 
The inputs to this script are described below:

| Parameter | Description                                                                        | Default       |
|-----------|------------------------------------------------------------------------------------|---------------|
| `-a`      | Path to the source code folder in the repository                                   | `N/A`         |
| `-d`      | Tag for generated docker image                                                     | `latest`      |
| `-e`      | Name of the pip environment file in the source code folder (e.g. requirements.txt) | `N/A`         |
| `-f`      | Python version to build with                                                       | `3.10`        |
| `-h`      | Print help                                                                         | `N/A`         |
| `-i`      | Add optional .dockerignore that will ignore extra folders like /data folders       | `N/A`         |
| `-m`      | Python file containing the main method                                             | `N/A`         |
| `-p`      | Build platform                                                                     | `linux/amd64` |
| `-r`      | Registry to publish the container image                                            | `None`        |
| `-s`      | GIT repository URL or local repository path                                        | `None`        |

Below you will find several examples projects you can build that have a requirements.txt. These are ML examples 
using LinearRegression that don't need CUDA.

As with the previous, to build example-6 from local source, do the following:

```bash
./create_docker_pip.sh -a example-6 -d l2c-example-6:arm64 -e requirements.txt -p linux/arm64 -m example6.py -s /path/to/l2c-examples
```

To build this same example by checking out the GIT repository, do the following:
```bash
./create_docker_pip.sh -a example-6 -d l2c-example-6:arm64 -e requirements.txt -p linux/arm64 -m example6.py -s https://github.com/navarroc/l2c-examples
```


To build example-7 from local source, do the following:

```bash
./create_docker_pip.sh -a example-7 -d l2c-example-7:amd64 -e requirements.txt -p linux/amd64 -m example7.py -s /path/to/l2c-examples
```

To build the same example by checking out the GIT repository, do the following:
```bash
./create_docker_pip.sh -a example-7 -d l2c-example-7:amd64 -e requirements.txt -p linux/amd64 -m example7.py -s https://github.com/navarroc/l2c-examples
```

To test running the l2c-example-7 image on your local machine, do the following:

```
docker run -it l2c-example-7:amd64
```

### Debugging

If you are trying the use the scripts to containerize your projects and are having issues, you can set the following ENV (environment) variable:

export CLEANUP=false

This will prevent the script from cleaning up the temporary directory where it created the Dockerfile. This may be a good starting point if you need
to customize the Dockerfile for specific project needs. For create_docker.sh, the temporary directory also has a `build-files` folder with the
cleaned environment file and the generated `run_tool.sh` that were added to the image. The script prints the location of the temporary directory
when it finishes, including when it stops because of an error.

The next section will talk about how you can run the examples on the different Campus systems (currently IL Campus Cluster, Delta, and Delta AI). 

### Running on Campus Cluster, Delta or DeltaAI

To simplify running containers on the Campus systems, you can utilize the run_apptainer.sh script to launch and test your job. In the current state,
it is more for testing since it starts a short lived job. In the future, more configuration will be added to allow longer running jobs. The following 
is a list of parameters that can be specified when running the script:

| Parameter | Description                                         | Default  |
|-----------|-----------------------------------------------------|----------|
| `-a`      | Account to submit job under                         | `N/A`    |
| `-b`      | Bindings to mount when running the image            | `N/A`    |
| `-d`      | Tag of  container to run                            | `latest` |
| `-g`      | Number of GPUs to request                           | `0` |
| `-h`      | Print help                                          | `N/A`    |
| `-i`      | Name of image to run                                | `N/A`    |
| `-p`      | Partition to run image                              | `N/A`    |
| `-r`      | Registry to pull the container image                | `None`   |
| `-w`      | Container Work directory where application is       | `None`   |

When running the script, if you are running an image from an external registry, then you may need to login to the container registry first. 
This will create a local token to access the repository. The examples below all are public images so no token should be necessary.

```bash
apptainer registry login --username <username> docker://ghcr.io
```

```bash
./run_apptainer.sh -a <account> -p <partition> -w /app -i l2c-example-1 -d amd64 -r ghcr.io/navarroc
```

```bash
./run_apptainer.sh -a <account> -p <partition> -w /app -i r-example-1 -d amd64 -r ghcr.io/navarroc
```

```bash
./run_apptainer.sh -a <account> -p <partition> -w /app -b "--bind output:/app/outputs" -i l2c-example-5 -d amd64 -r ghcr.io/navarroc eval --content-image images/content-images/amber.jpg --model saved_models/mosaic.pth --output-image /app/outputs/output-normal2.jpg
```

In the above example, you will need to make sure you create a directory called "output" so it can be mounted to the image. This allows outputs written to
be available outside the container. Also, in all examples, you will need to replace <account> and <partition> for your allocation on the machines.

For DeltaAI, you will need to specify 1 or more GPUs or the job will not run.


