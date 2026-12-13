# CPU-only llama.cpp server with Qwen4-35B-A3B baked into the image
# Build:  docker compose build      (downloads ~32 GB once)
# Run:    docker compose up -d

ARG MODEL_REPO=unsloth/Qwen4-35B-A3B-GGUF
ARG MODEL_QUANT=UD-IQ4_XS

############################
# Stage 1: build llama.cpp #
############################
FROM ubuntu:26.04 AS build

ARG DEBIAN_FRONTEND=noninteractive
# Pin a commit/tag for reproducible builds; "master" = latest (needed for Qwen4 support)
ARG LLAMA_CPP_REF=master
# ON  = optimise for the CPU of the machine that builds the image (fastest, not portable)
# OFF = portable build that runs on any x86-64 CPU (slower)
ARG GGML_NATIVE=ON
# OFF = llama.cpp's own CPU kernels (recommended); ON = use OpenBLAS for prompt processing
ARG GGML_BLAS=OFF

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake git ca-certificates pkg-config \
        libcurl4-openssl-dev libssl-dev libopenblas-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN git clone https://github.com/ggml-org/llama.cpp . \
    && git checkout "${LLAMA_CPP_REF}"

RUN cmake -B build \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=OFF \
        -DGGML_CUDA=OFF \
        -DGGML_NATIVE=${GGML_NATIVE} \
        -DGGML_BLAS=${GGML_BLAS} \
        -DGGML_BLAS_VENDOR=OpenBLAS \
        -DLLAMA_BUILD_TESTS=OFF \
        -DLLAMA_BUILD_EXAMPLES=OFF \
    && cmake --build build --config Release -j"$(nproc)" --target llama-server llama-cli llama-bench

################################
# Stage 2: download the model  #
################################
FROM python:3.13-slim AS model

ARG MODEL_REPO
ARG MODEL_QUANT

RUN pip install --no-cache-dir "huggingface_hub[cli]"

# Only the chosen quant folder (split GGUF files, engram included)
RUN hf download "${MODEL_REPO}" \
        --include "${MODEL_QUANT}/*.gguf" \
        --local-dir /models \
    && rm -rf /models/.cache \
    && ls -lh /models/${MODEL_QUANT}

#########################
# Stage 3: slim runtime #
#########################
FROM ubuntu:26.04

ARG DEBIAN_FRONTEND=noninteractive
# 26.04 uses the 64-bit time_t package names (libssl3t64); "curl" also pulls in libcurl4t64
RUN apt-get update && apt-get install -y --no-install-recommends \
        libssl3t64 libgomp1 libopenblas0 ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /src/build/bin/llama-server /src/build/bin/llama-cli /src/build/bin/llama-bench /usr/local/bin/

# The model (~32 GB) as its own layer
COPY --from=model /models /models

# Entrypoint finds the (first part of the) GGUF, so any quant works without path edits
RUN printf '%s\n' \
    '#!/bin/sh' \
    'set -e' \
    'MODEL=$(ls /models/*/*-00001-of-*.gguf 2>/dev/null | head -n1)' \
    '[ -n "$MODEL" ] || MODEL=$(ls /models/*/*.gguf | head -n1)' \
    'echo "Using model: $MODEL"' \
    'exec llama-server -m "$MODEL" "$@"' \
    > /usr/local/bin/start-server && chmod +x /usr/local/bin/start-server

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10m --retries=3 \
    CMD curl -fs http://127.0.0.1:8080/health || exit 1

ENTRYPOINT ["start-server"]
CMD ["--host", "0.0.0.0", "--port", "8080"]
