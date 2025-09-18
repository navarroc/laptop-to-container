#!/bin/bash

APP_DIR="."
APP_MAIN=""
APP_ENV_NAME=""

while getopts "a:e:m:" opt; do
    case $opt in
        a)
            APP_DIR="$OPTARG"
	    ;;
        e)
            APP_ENV_NAME="$OPTARG"
	    ;;
        m)
            APP_MAIN="$OPTARG"
	    ;;
    esac
done

echo "hello world"
echo $APP_DIR
echo $APP_MAIN
echo $APP_ENV_NAME

APP_DIR_DOCKER=".$APP_DIR/*"

APP_MAIN_PATH="./$APP_MAIN"



#echo $APP_DIR_DOCKER

sed -e "s|{{ APP_DIR }}|$APP_DIR_DOCKER|g" \
    template/Dockerfile.tpl > Dockerfile

#sed -e "s|{{ APP_MAIN }}|$APP_MAIN_PATH|g" \
#    template/run_tool.tpl > run_tool.sh
sed -e "s|{{ APP_ENVIRONMENT }}|$APP_ENV_NAME|g" \
    -e "s|{{ APP_MAIN }}|$APP_MAIN_PATH|g" \
    template/run_tool.tpl > run_tool.sh



