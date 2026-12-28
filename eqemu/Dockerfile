# ============================================================
# Stage 1: Build EQEmu source
# ============================================================
FROM debian:12-slim AS build

# ------------------------------------------------------------
# Install build dependencies
# ------------------------------------------------------------
RUN apt-get update && \
    apt-get upgrade -y --no-install-recommends && \
    apt-get install -y --no-install-recommends \
        gdb \
        libboost-all-dev \
		ca-certificates \
        build-essential \
        cmake \
        ccache \
        curl \
        git \
        libdbd-mysql-perl \
        libio-stringy-perl \
        libjson-perl \
        liblua5.1-0 \
        liblua5.1-0-dev \
        libluabind-dev \
        libmysql++-dev \
        default-libmysqlclient-dev \
        libperl-dev \
        libsodium-dev \
        libssl-dev \
        libminizip-dev \
        libtool \
        lua5.1 \
        ninja-build \
        perl \
        pkg-config \
        unzip \
        zip \
        uuid-dev \
        wget \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------
# Download source and submodules
# ------------------------------------------------------------
# Clone EQPVP source with submodule support
ARG EQEMU_REPO_REF=master
RUN git init /src && \
    cd /src && \
    git remote add origin https://github.com/EQEmu/EQEmu.git && \
    git fetch --depth 1 origin ${EQEMU_REPO_REF} && \
    git checkout --detach FETCH_HEAD && \
    git submodule update --init --depth 1 --recursive

# ------------------------------------------------------------
# Configure and compile
# ------------------------------------------------------------
WORKDIR /build

RUN cmake \
    -S /src \
    -B /build \
    -G "Unix Makefiles" \
    -DCMAKE_BUILD_TYPE=Release \
    -DEQEMU_BUILD_LOGIN=ON \
    -DEQEMU_BUILD_LUA=ON \
    -DEQEMU_BUILD_PERL=ON \
    -DEQEMU_BUILD_SERVER=ON

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG BUILD_JOBS=8

RUN cmake --build /build \
    --parallel ${BUILD_JOBS} \
    --verbose \
    2>&1 | tee /build/compile.log


# ============================================================
# Stage 3: EQEmu runtime
# ============================================================
FROM debian:12-slim AS runtime

ENV TZ=America/Chicago
ENV EQEMU_LAUNCHER=default
ENV UMASK=022

ARG PUID=1000
ENV PUID=${PUID}
ARG PGID=1000
ENV PGID=${PGID}

# ------------------------------------------------------------
# Install runtime dependencies ONLY
# ------------------------------------------------------------
RUN apt-get update && \
    apt-get upgrade -y --no-install-recommends && \
    apt-get install -y --no-install-recommends \
		bash \
        ca-certificates \
		curl \
		git \
		jq \
        libmariadb3 \
        libssl3 \
        libsodium23 \
        zlib1g \
        libluajit-5.1-2 \
        libuv1 \
        libuuid1 \
        libstdc++6 \
        libgcc-s1 \
		mariadb-client \
		supervisor \
        tzdata \
		gdb \
		gosu \
		unzip \
		libdbi-perl \
		libdbd-mysql-perl \
		libjson-perl \
		libnet-telnet-perl \
    && ln -snf /usr/share/zoneinfo/$TZ /etc/localtime \
    && echo "$TZ" > /etc/timezone \
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------
# Supervisor Config
# ------------------------------------------------------------
COPY supervisord.conf /etc/supervisor/supervisord.conf

# ------------------------------------------------------------
# Create EQEmu user
# ------------------------------------------------------------
RUN groupadd --gid ${PGID} eqemu && \
    useradd \
        --uid ${PUID} \
        --gid ${PGID} \
        --create-home \
        --shell /bin/bash \
        eqemu

# ------------------------------------------------------------
# Create server directory
# ------------------------------------------------------------
RUN mkdir -p /home/eqemu/server/assets/patches \
             /home/eqemu/server/assets/opcodes \
             /home/eqemu/server/bin \
             /home/eqemu/server/logs \
             /home/eqemu/server/shared \
             /home/eqemu/server/mods \
             /home/eqemu/server/import \
             /home/eqemu/server/export \
             /home/eqemu/server/maps \
             /home/eqemu/server/quests && \
    chown -R eqemu:eqemu /home/eqemu

# ------------------------------------------------------------
# Keep shipped content outside bind-mount targets for first-run seeding
# ------------------------------------------------------------
RUN mkdir -p /opt/eqemu/defaults/assets/patches \
             /opt/eqemu/defaults/assets/opcodes \
             /opt/eqemu/defaults/mods && \
    chown -R eqemu:eqemu /opt/eqemu

# ------------------------------------------------------------
# Copy EQEmu artifacts
# ------------------------------------------------------------
COPY --from=build --chown=eqemu:eqemu /build/bin /home/eqemu/server/bin
COPY --from=build --chown=eqemu:eqemu /src/utils/patches/patch_*.conf /opt/eqemu/defaults/assets/patches/
COPY --from=build --chown=eqemu:eqemu /src/utils/patches/*opcodes.conf /opt/eqemu/defaults/assets/opcodes/
COPY --from=build --chown=eqemu:eqemu /src/utils/mods/* /opt/eqemu/defaults/mods/
COPY --from=build --chown=eqemu:eqemu /src/loginserver/login_util/*.conf /opt/eqemu/defaults/assets/opcodes/
COPY --chown=eqemu:eqemu eqemu_config.json /opt/eqemu/defaults/eqemu_config.json
COPY --from=build --chown=eqemu:eqemu /src/loginserver/login_util/login.json /opt/eqemu/defaults/login.json
COPY --from=build --chown=eqemu:eqemu /src/loginserver/login_util/login_schema.sql /opt/eqemu/defaults/login_schema.sql

RUN cp -a /opt/eqemu/defaults/assets/. /home/eqemu/server/assets/ && \
    cp -a /opt/eqemu/defaults/mods/. /home/eqemu/server/mods/ && \
    cp -a /opt/eqemu/defaults/login.json /home/eqemu/server/login.json && \
    cp -a /opt/eqemu/defaults/eqemu_config.json /home/eqemu/server/eqemu_config.json

# ------------------------------------------------------------
# Runtime configuration
# ------------------------------------------------------------
COPY --chown=eqemu:eqemu initialize-data.sh /usr/local/bin/initialize-data.sh
COPY --chown=eqemu:eqemu entrypoint.sh /usr/local/bin/entrypoint.sh

RUN chmod +x \
    /usr/local/bin/initialize-data.sh \
    /usr/local/bin/entrypoint.sh

WORKDIR /home/eqemu/server

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

CMD ["/usr/bin/supervisord", "-n", "-c", "/etc/supervisor/supervisord.conf"]