#!/bin/sh
set -eu

export USR_NAME=rllab

HOST_USER_NAME="${SUDO_USER:-$(id -un)}"
HOST_USER_ID="$(id -u "${HOST_USER_NAME}")"
HOST_USER_GROUP_ID="$(id -g "${HOST_USER_NAME}")"
HOST_HOME="$(getent passwd "${HOST_USER_NAME}" | cut -d: -f6)"
REPO_ROOT="$(pwd)"
CONTAINER_PROJECT="/home/${USR_NAME}/docker_PiPER_env_ver2"

if [ -n "${DISPLAY:-}" ]; then
	xhost local:root
	DISPLAY_ARGS="--volume /tmp/.X11-unix:/tmp/.X11-unix -e DISPLAY=unix${DISPLAY}"
else
	DISPLAY_ARGS=""
fi

if [ -f "${HOST_HOME}/.Xauthority" ]; then
	XAUTH_ARGS="--volume ${HOST_HOME}/.Xauthority:/home/${USR_NAME}/.Xauthority -e XAUTHORITY=/home/${USR_NAME}/.Xauthority"
else
	XAUTH_ARGS=""
fi

docker run --rm -it \
	--name piper-env-image2 \
	-w /home/${USR_NAME}/workspace \
	--volume "${REPO_ROOT}:${CONTAINER_PROJECT}" \
	--volume "$(pwd)"/workspace:/home/${USR_NAME}/workspace \
	--volume "$(pwd)"/catkin_ws:/home/${USR_NAME}/catkin_ws \
	${XAUTH_ARGS} \
	${DISPLAY_ARGS} \
	--privileged --net=host --ipc=host \
	--device=/dev/video0 \
	--device=/dev/video1 \
	--device=/dev/video2 \
	--device=/dev/video3 \
	-e DOCKER_USER_NAME="${USR_NAME}" \
	-e DOCKER_USER_ID="${HOST_USER_ID}" \
	-e DOCKER_USER_GROUP_NAME="${USR_NAME}" \
	-e DOCKER_USER_GROUP_ID="${HOST_USER_GROUP_ID}" \
	docker-piper-env-template2 bash
	# --gpus all \
	# --device /dev/input/js1:/dev/input/js1 \
	# --device /dev/input/js2:/dev/input/js2 \
	# --device /dev/ttyUSB0:/dev/ttyUSB0 \
	# --device /dev/ttyACM0:/dev/ttyACM0 \
