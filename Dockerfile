FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        fontforge \
        fonttools \
        git \
        libharfbuzz-bin \
        make \
        nodejs \
        npm \
        python3 \
        python3-fontforge \
        python3-pip \
        python3-venv \
        woff2 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /work
ENTRYPOINT []
CMD ["bash"]
