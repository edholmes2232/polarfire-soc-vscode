# Stage 1: Grab the SoftConsole image to extract its files
FROM docker.io/edholmes2232/softconsole:2022.2 AS softconsole_source

# Stage 2: Use Libero as the primary environment
FROM docker.io/edholmes2232/libero:2025.2

ARG USERNAME=vscode
ARG USER_UID=1000
ARG USER_GID=1000

# Install common developer tools for the container environment.
RUN apt-get update && apt-get install -y --no-install-recommends \
    apt-utils \
    build-essential \
    ca-certificates \
    curl \
    git \
    sudo \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root user for VS Code and allow passwordless sudo.
RUN groupadd --gid ${USER_GID} ${USERNAME} || true \
    && useradd -m -s /bin/bash -u ${USER_UID} -g ${USER_GID} ${USERNAME} \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 0440 /etc/sudoers.d/${USERNAME}

# Copy the SoftConsole installation directory into the Libero image.
# Note: Adjust "/usr/local/microchip/SoftConsole-v2022.2" to match the 
# exact installation path used inside your SoftConsole Docker image.
COPY --from=softconsole_source /usr/local/microchip /usr/local/microchip

ENV PATH="/usr/local/microchip/SoftConsole-v2022.2/riscv-unknown-elf-gcc/bin:${PATH}"
ENV SC_INSTALL_DIR=/usr/local/microchip/SoftConsole-v2022.2-RISC-V-747
ENV HOME=/home/${USERNAME}
WORKDIR /workspace
USER ${USERNAME}

