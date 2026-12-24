# WindBlows: Because Windows Fucking Sucks
# Bazzite KDE, dressed as the love child of Windows 7 and Windows 8.1.

# Which Bazzite to build on. The GitHub workflow builds all three:
#   ghcr.io/ublue-os/bazzite:stable              AMD and Intel graphics
#   ghcr.io/ublue-os/bazzite-nvidia-open:stable  NVIDIA GTX 16 / RTX, desktop
#   ghcr.io/ublue-os/bazzite-deck-nvidia:stable  NVIDIA GTX 16 / RTX, Steam Gaming Mode
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite:stable

# Build scripts and the files copied into the image. This stage is only
# mounted during the build, never shipped.
FROM scratch AS ctx
COPY build_files /
COPY system_files /system_files

FROM ${BASE_IMAGE}

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    bash /ctx/build.sh

# Verify the final image is a valid bootable container.
RUN bootc container lint
