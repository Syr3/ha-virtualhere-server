FROM ghcr.io/home-assistant/aarch64-base-debian:bookworm

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# x86_64 host (HAOS generic-x86-64). See build.yaml for the base image rationale.
ARG VH_SERVER_BINARY=vhusbdarm64

# usbutils is kept deliberately: `lsusb` inside the container is the fastest way
# to tell "the host doesn't see the dongle" from "the container doesn't see it".
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        usbutils \
    && curl -fsSL -o /usr/local/sbin/vhusbd \
        "https://www.virtualhere.com/sites/default/files/usbserver/${VH_SERVER_BINARY}" \
    && chmod +x /usr/local/sbin/vhusbd \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

COPY run.sh /
RUN chmod a+x /run.sh

CMD ["/run.sh"]
