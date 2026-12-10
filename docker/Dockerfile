# ZWRT zte/zx279133 build environment
# Used by .github/workflows/_build-device.yml ("use_docker: true").
FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
      autoconf automake bash bc bison build-essential ca-certificates ccache \
      clang cpio curl file flex g++ gawk gettext git libelf-dev libncurses-dev \
      libssl-dev nano patch perl python3 python3-dev python3-setuptools quilt \
      rsync subversion sudo time unzip wget xsltproc zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

ENV CCACHE_DIR=/build/.ccache \
    HOME=/tmp \
    LC_ALL=C

WORKDIR /build
