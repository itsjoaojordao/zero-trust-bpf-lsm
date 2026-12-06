FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      bash \
      coreutils \
      ca-certificates \
      python3 && \
    rm -rf /var/lib/apt/lists/*

RUN useradd --create-home --uid 1001 --shell /bin/bash lab && \
    mkdir -p /opt/lab/bin /opt/lab/public /opt/lab/secure

COPY workload/bin/ /opt/lab/bin/
COPY workload/public/ /opt/lab/public/
COPY workload/secure/ /opt/lab/secure/
COPY scripts/benchmarks/benchmark.py /opt/lab/bin/benchmark.py

RUN chown -R lab:lab /opt/lab && \
    chmod 0755 /opt/lab/bin/*.sh && \
    chmod 0644 /opt/lab/public/data.txt /opt/lab/secure/secret.txt && \
    chmod 0644 /opt/lab/bin/benchmark.py

USER lab
WORKDIR /opt/lab
CMD ["sleep", "infinity"]
