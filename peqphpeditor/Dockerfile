# ============================================================
# Stage 1: Download application source
# ============================================================
FROM alpine:3.22 AS source

RUN apk add --no-cache git ca-certificates

ARG PEQ_EDITOR_REPO_REF=master
RUN git init /src && \
	cd /src && \
	git remote add origin https://github.com/ProjectEQ/peqphpeditor.git && \
	git fetch --depth 1 origin ${PEQ_EDITOR_REPO_REF} && \
	git checkout --detach FETCH_HEAD


# ============================================================
# Stage 2: Build production image
# ============================================================
FROM php:8.5-apache

LABEL maintainer="PEQ Docker"
LABEL description="PEQ PHP Editor"


# ------------------------------------------------------------
# Environment variables
# ------------------------------------------------------------
ENV APACHE_DOCUMENT_ROOT=/var/www/html \
	DB_HOST=localhost \
	DB_USER=username \
	DB_PASSWORD= \
	DB_NAME=database_name \
	DB_PORT=3306 \
	USE_CONTENT_DB=FALSE \
	CONTENT_DB_HOST=remote_host \
	CONTENT_DB_USER=remote_username \
	CONTENT_DB_PASSWORD= \
	CONTENT_DB_NAME=remote_database_name \
	CONTENT_DB_PORT=3306 \
	NPC_LIST=1 \
	SPAWNGROUP_LIMIT=150 \
	QUEST_PATH=/quests \
	PERL_PATH=perl \
	EXPANSION_LIMIT=22 \
	EDITOR_LOGIN= \
	EDITOR_PASSWORD= \
	LOG_DIRECTORY=logs \
	LOG_SQL_WRITE_QUERIES=1 \
	LOG_ALL_SQL_QUERIES=0 \
	LOG_SQL_ERRORS=0 \
	ENABLE_USER_LOGIN=1 \
	GUEST_MODE_ENABLE=0


# ------------------------------------------------------------
# Install PHP dependencies and Apache configuration
# ------------------------------------------------------------
RUN apt-get update \
	&& apt-get upgrade -y --no-install-recommends \
	&& apt-get install -y --no-install-recommends \
		ca-certificates \
		mariadb-client \
	&& docker-php-ext-install -j"$(nproc)" \
		mysqli \
		pdo_mysql \
	&& a2enmod rewrite \
	&& rm -rf /var/lib/apt/lists/*


# ------------------------------------------------------------
# PHP configuration
# ------------------------------------------------------------
COPY php.ini /usr/local/etc/php/conf.d/peq.ini


# ------------------------------------------------------------
# Application source
# ------------------------------------------------------------
COPY --from=source /src/ /var/www/html/
COPY --from=source /src/config.php.dist /var/www/html/config.php


# ------------------------------------------------------------
# Startup scripts
# ------------------------------------------------------------
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

RUN chmod 755 /usr/local/bin/docker-entrypoint.sh


# ------------------------------------------------------------
# Container configuration
# ------------------------------------------------------------
EXPOSE 80

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]

CMD ["apache2-foreground"]