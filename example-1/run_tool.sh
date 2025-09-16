#!/bin/bash

echo "Activate environment and run script"
# Activate pyincore environment
source /opt/conda/etc/profile.d/conda.sh

# TODO - inject this from the script
conda activate l2c-example-1

# Run script with all parameters passed from the command line
# TODO - inject this from the cript
python ./example1.py "$@"
