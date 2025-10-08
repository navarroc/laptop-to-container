#!/bin/bash

echo "Run the example with bash"

# Run script with all parameters passed from the command line
# TODO - inject this from the cript
python {{ APP_MAIN }} "$@"
