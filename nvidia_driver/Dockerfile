FROM ubuntu:24.04

# Tools to build the driver for the running Home Assistant OS kernel
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bc bison ca-certificates curl file flex gcc jq kmod libc6-dev libelf-dev libssl-dev \
        libffmpeg-nvenc-dev lz4 make patch perl python3 squashfs-tools tzdata-legacy xz-utils zstd \
    && rm -rf /var/lib/apt/lists/*

# 580 is the last NVIDIA driver for Maxwell, Pascal and Volta cards.
# It comes from NVIDIA directly and stays unmodified.
ARG DRIVER=580.196.11
ARG DRIVER_SHA256=ffc99e852d31cc0d01d246a35374c8ff18035b4adb328ead4cd06ef878dac57e
RUN curl -fsSL --retry 8 --retry-all-errors -o /tmp/nvidia.run "https://download.nvidia.com/XFree86/Linux-x86_64/${DRIVER}/NVIDIA-Linux-x86_64-${DRIVER}.run" \
    && echo "${DRIVER_SHA256}  /tmp/nvidia.run" | sha256sum -c - \
    && sh /tmp/nvidia.run --extract-only --target /tmp/nvidia \
    && mkdir /opt/nvidia \
    && cd /tmp/nvidia \
    && cp -r kernel LICENSE supported-gpus/supported-gpus.json /opt/nvidia/ \
    && cp nvidia-smi /usr/bin/ \
    && cp "libcuda.so.${DRIVER}" "libnvcuvid.so.${DRIVER}" "libnvidia-ml.so.${DRIVER}" \
        "libnvidia-ptxjitcompiler.so.${DRIVER}" /usr/lib/x86_64-linux-gnu/ \
    && ldconfig \
    && echo "${DRIVER}" > /opt/nvidia/version \
    && rm -rf /tmp/nvidia /tmp/nvidia.run

COPY symvers.py card_test.c /opt/nvidia/
RUN gcc -O2 -Wall -o /usr/bin/card_test /opt/nvidia/card_test.c
COPY run.sh /run.sh

# At boot, Home Assistant waits for "healthy" before it starts anything else
HEALTHCHECK --interval=30s --start-period=5m --start-interval=1s CMD test -e /run/healthy
CMD ["bash", "/run.sh"]
