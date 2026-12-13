FROM maven:3.9-eclipse-temurin-21 AS builder
WORKDIR /build
COPY app/ .
RUN --mount=type=cache,target=/root/.m2/repository \
    mvn -B -ntp clean package && tar -czf /app.tar.gz -C target app.jar

FROM debian:trixie-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends ansible-core openssh-client \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /ansible
COPY --from=builder /app.tar.gz /artifacts/app.tar.gz
COPY ansible/ .
COPY --chmod=755 docker/master.sh /usr/local/bin/master.sh
CMD ["/usr/local/bin/master.sh"]
