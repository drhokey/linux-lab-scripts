FROM jenkins/inbound-agent:latest

USER root

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    rpm \
    cpio \
    && rm -rf /var/lib/apt/lists/*

USER jenkins
