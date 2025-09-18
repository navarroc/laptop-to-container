#!/bin/bash

APP_DIR="."

while getopts a:c opt; do
    case $opt in
    a)
        APP_DIR="$OPTARG"
	;;
    c)
        CUDA_VERSION="$OPTARG"
    esac
done

echo "hello world"
echo $APP_DIR

APP_DIR_DOCKER=".$APP_DIR"

echo $APP_DIR_DOCKER

sed -e "s|{{ APP_DIR }}|$APP_DIR_DOCKER|g" \
    template/Dockerfile.tpl > Dockerfile


