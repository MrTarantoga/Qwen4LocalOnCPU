# Qwen4 Local on CPU

Run **Qwen4-35B-A3B** entirely on your local machine using Docker and llama.cpp — no GPU required.

## Overview

This project provides a fully containerized solution for running the Qwen4-35B-A3B language model locally on CPU hardware. The model is baked directly into the Docker image, making it self-contained and easy to deploy.

### Key Features

- **CPU-only inference** - Optimized for systems without GPU
- **Self-contained Docker image** - Model included in the build (~32 GB)
- **OpenAI-compatible API** - Works with any OpenAI client or coding agent
- **Configurable context length** - Up to 400K tokens (Qwen4's native limit)
- **Flash attention & quantized KV cache** - Memory-efficient inference
- **Multi-token prediction support** - Optional speed boost via draft-mtp

## Requirements

- **Docker** with Compose V2
- **32 GB RAM** recommended (UD-IQ4_XS quantization)
- **x86-64 CPU** (AVX2 or newer recommended for best performance)
- **~40 GB disk space** (for image build and model storage)

## Quick Start

### 1. Clone the repository

```bash
git clone <your-repo-url>
cd Qwen4LocalOnCPU
```

### 2. Configure settings (optional)

Edit `.env` to customize your setup:

```bash
# Model quantization level
QWEN_QUANT=UD-IQ4_XS      # Options: UD-Q4_K_XL, UD-IQ4_XS, UD-IQ2_XXS

# CPU threads (physical cores for generation)
THREADS=8

# Prompt processing threads (try logical CPUs with nproc)
THREADS_BATCH=8

# Context length (max 1048576; coding agents need >= 32768)
CTX=400000

# OpenBLAS for prompt processing (benchmark before enabling)
GGML_BLAS=OFF
```

### 3. Build the Docker image

```bash
docker compose build
```

**Note:** This downloads ~32 GB of model data on first build. Be patient!

### 4. Start the server

```bash
docker compose up -d
```

The server will be available at `http://127.0.0.1:8080`

### 5. Test the API

```bash
curl http://127.0.0.1:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "qwen4",
    "messages": [{"role": "user", "content": "Hello!"}]
  }'
```

## Configuration Files

### `.env`

Environment variables for runtime configuration:

| Variable | Default | Description |
|----------|---------|-------------|
| `QWEN_QUANT` | `UD-IQ4_XS` | Model quantization level (baked into image) |
| `THREADS` | `8` | Generation threads (physical cores) |
| `THREADS_BATCH` | `8` | Prompt processing threads (logical CPUs) |
| `CTX` | `400000` | Context window size |
| `GGML_BLAS` | `OFF` | Enable OpenBLAS for prompt processing |

### `docker-compose.yml`

Container orchestration with:
- Memory limit: 26 GB (leaves room for desktop + KV cache)
- Port binding: localhost only (`127.0.0.1:8080`)
- Auto-restart policy
- Optimized llama.cpp flags for CPU inference

### `Dockerfile`

Multi-stage build:
1. **Build stage**: Compiles llama.cpp from source
2. **Model stage**: Downloads Qwen4 GGUF files from Hugging Face
3. **Runtime stage**: Slim Ubuntu image with only necessary dependencies

### `opencode.jsonc`

OpenCode configuration for integrating with the local model (optional).

## Model Quantization Options

Choose based on your available RAM:

| Quant | Size | RAM Usage | Quality | Recommended For |
|-------|------|-----------|---------|-----------------|
| `UD-Q4_K_XL` | ~35 GB | 32+ GB | Highest | Idle machines with max RAM |
| `UD-IQ4_XS` | ~32 GB | 28-30 GB | High | **Default** - balanced choice |
| `UD-IQ2_XXS` | ~16 GB | 14-16 GB | Good | Lower-end systems |

Change quantization in `.env` and rebuild:

```bash
QWEN_QUANT=UD-Q4_K_XL docker compose build
```

## Performance Tuning

### Thread Configuration

Find your CPU specs:

```bash
# Physical cores × sockets
lscpu | grep -E "^Core\(s\) per socket|^Socket\(s\)"

# Logical CPUs (hyperthreading)
nproc
```

Set in `.env`:
- `THREADS` = physical cores (for generation)
- `THREADS_BATCH` = logical CPUs (for prompt processing)

### Context Length

Larger context = more RAM usage at startup:

```bash
# If container gets killed (exit code 137), reduce:
CTX=262144   # instead of 400000
CTX=131072   # further reduction
CTX=65536    # minimum for most use cases
```

### Flash Attention & KV Cache

Already enabled in `docker-compose.yml`:
- `-fa on` - Flash attention
- `-ctk q8_0` / `-ctv q8_0` - 8-bit KV cache (halves memory usage)

### Multi-Token Prediction

Enabled by default (`--spec-type draft-mtp`). If slower on your CPU, remove these lines from `docker-compose.yml`:

```yaml
- --spec-type
- draft-mtp
- --spec-draft-n-max
- "2"
```

## Usage with Coding Agents

### OpenCode Integration

The included `opencode.jsonc` configures OpenCode to use the local model:

```jsonc
{
  "model": "llamacpp/qwen4",
  "providers": {
    "llamacpp": {
      "baseURL": "http://127.0.0.1:8080/v1",
      "apiKey": "local"
    }
  }
}
```

Copy to project root or merge with your existing OpenCode config.

### Other Tools

Works with any tool supporting OpenAI-compatible APIs:
- **Cline** (VS Code extension)
- **Continue.dev**
- **Qwen Code**
- Custom applications via REST API

Example endpoint: `http://127.0.0.1:8080/v1/chat/completions`

## Troubleshooting

### Container killed at startup (exit code 137)

Reduce context length in `.env`:
```bash
CTX=131072  # or lower
```

Then rebuild and restart:
```bash
docker compose down
docker compose build
docker compose up -d
```

### Slow inference

1. Check thread counts match your CPU
2. Try disabling multi-token prediction (see Performance Tuning)
3. Ensure `GGML_NATIVE=ON` in Dockerfile (default)
4. Monitor memory usage: `docker stats qwen4`

### Out of memory errors

1. Use smaller quantization (`UD-IQ2_XXS`)
2. Reduce context length (`CTX`)
3. Close other memory-intensive applications
4. Check container memory limit in `docker-compose.yml`

### Model not found after build

Verify the model downloaded correctly:
```bash
docker compose run --rm qwen4 ls -lh /models/
```

If missing, rebuild with verbose output:
```bash
docker compose build --progress=plain
```

## Architecture

```
┌─────────────────────────────────────────┐
│         Docker Container               │
│  ┌──────────────────────────────────┐  │
│  │   llama.cpp Server              │  │
│  │   - Qwen4-35B-A3B (GGUF)       │  │
│  │   - CPU optimized kernels      │  │
│  │   - OpenAI-compatible API       │  │
│  └──────────────────────────────────┘  │
│              ↑                         │
│         Port 8080                     │
└─────────────────────────────────────────┘
           ↓
    Localhost Only
```

## Advanced Configuration

### Expose on LAN

Edit `docker-compose.yml`:
```yaml
ports:
  - "8080:8080"  # instead of "127.0.0.1:8080:8080"
```

### Portable Build (different CPU)

In `Dockerfile`, change:
```dockerfile
ARG GGML_NATIVE=OFF
```

This creates a build that runs on any x86-64 CPU but may be slower.

### Pin llama.cpp Version

For reproducible builds, pin a commit hash in `docker-compose.yml`:
```yaml
args:
  LLAMA_CPP_REF: abc123def456  # specific commit
```

## Resource Usage

| Component | Approximate Usage |
|-----------|------------------|
| Model weights (UD-IQ4_XS) | ~32 GB |
| KV cache (400K context, q8_0) | ~8-12 GB |
| Runtime overhead | ~2-4 GB |
| **Total** | **~42-48 GB** |

Adjust `mem_limit` in `docker-compose.yml` accordingly.

## License

This project uses:
- **llama.cpp**: MIT License
- **Qwen4 Model**: Check [Qwen licensing](https://github.com/QwenLM/Qwen) for model terms
- **Ubuntu 26.04**: Ubuntu license

## Contributing

Contributions welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Submit a pull request

## Support

For issues related to:
- **This setup**: Open an issue in this repository
- **llama.cpp**: See [llama.cpp discussions](https://github.com/ggml-org/llama.cpp/discussions)
- **Qwen4 model**: See [QwenLM documentation](https://github.com/QwenLM/Qwen4)

---

**Built with ❤️ for local AI on commodity hardware**
