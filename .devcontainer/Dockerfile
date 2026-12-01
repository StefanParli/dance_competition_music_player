FROM ghcr.io/cirruslabs/flutter:stable

USER root

RUN apt-get update && apt-get install -y --no-install-recommends \
    clang \
    cmake \
    ninja-build \
    pkg-config \
    libgtk-3-dev \
    libstdc++-12-dev \
    libgstreamer1.0-dev \
    libgstreamer-plugins-base1.0-dev \
    gstreamer1.0-plugins-base \
    gstreamer1.0-plugins-good \
    gstreamer1.0-pulseaudio \
    gstreamer1.0-tools \
    gstreamer1.0-libav \
    chromium \
    curl \
    xz-utils \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL \
    https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.1-stable.tar.xz \
    -o /tmp/flutter.tar.xz \
    && rm -rf /sdks/flutter \
    && mkdir -p /sdks/flutter \
    && tar -xJf /tmp/flutter.tar.xz --strip-components=1 -C /sdks/flutter \
    && rm /tmp/flutter.tar.xz

ENV CHROME_EXECUTABLE=/usr/bin/chromium
