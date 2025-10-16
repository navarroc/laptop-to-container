#!/bin/bash

echo "Activate environment and run script"

# Activate pyincore environment
source /opt/conda/etc/profile.d/conda.sh

# Activate environment specified by the user
conda activate {{ APP_ENVIRONMENT }}

# Run script with all parameters passed from the command line
python {{ APP_MAIN }} "$@"
