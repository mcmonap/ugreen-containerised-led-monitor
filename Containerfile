# ============================================================
# Stage 1: Build the UGREEN LED controller
# ============================================================

FROM docker.io/library/fedora:latest AS builder

RUN dnf install -y \
    git \
    gcc-c++ \
    make \
    glibc-static \
    libstdc++-static \
    && dnf clean all

RUN git clone https://github.com/miskcoo/ugreen_leds_controller.git /src \
    && make -C /src/cli


# ============================================================
# Stage 2: Minimal runtime image
# ============================================================

FROM docker.io/library/alpine:latest

# Bash is required by our monitoring script.
# BusyBox supplies sleep, readlink and other basic utilities.
RUN apk add --no-cache bash

# Copy the statically linked LED controller
COPY --from=builder /src/cli/ugreen_leds_cli \
    /usr/local/bin/ugreen_leds_cli

# Copy our activity-monitoring script
COPY ugreen-led-monitor.sh \
    /usr/local/bin/ugreen-led-monitor.sh

RUN chmod 0755 \
    /usr/local/bin/ugreen_leds_cli \
    /usr/local/bin/ugreen-led-monitor.sh

# Preserve the upstream licence
COPY --from=builder /src/LICENSE \
    /usr/share/licenses/ugreen_leds_controller/LICENSE

# Start monitoring
ENTRYPOINT ["/bin/bash", "/usr/local/bin/ugreen-led-monitor.sh"]
