# GitHub Actions Setup

## Required Secrets

Before the workflow can push to Docker Hub, configure these secrets in your repository:

1. Go to **Settings** → **Secrets and variables** → **Actions**
2. Add the following secrets:

| Secret Name | Description | Example |
|-------------|-------------|---------|
| `DOCKERHUB_USERNAME` | Your Docker Hub username | `mrtarantoga` |
| `DOCKERHUB_TOKEN` | Docker Hub access token (not password) | `dckr_pat_xxxxxxxxxxxxx` |

### Creating a Docker Hub Access Token

1. Log in to [Docker Hub](https://hub.docker.com/)
2. Go to **Account Settings** → **Security**
3. Click **New Access Token**
4. Name it (e.g., "GitHub Actions - Qwen4")
5. Set permissions to **Read, Write, Delete**
6. Copy the token and add it as `DOCKERHUB_TOKEN` secret

## Workflow Triggers

The workflow runs automatically on:

- **Push to `main`** - Builds all quantization variants and pushes with `latest` tag
- **Version tags** (`v*`) - Builds tagged releases (e.g., `v1.0.0`)
- **Pull requests** - Builds for validation but doesn't push
- **Manual trigger** - Via GitHub UI with custom quantization option

## Build Matrix

The workflow builds three quantization variants in parallel:

- `UD-IQ4_XS` (~32 GB) - Default, balanced choice
- `UD-Q4_K_XL` (~35 GB) - Highest quality
- `UD-IQ2_XXS` (~16 GB) - Lower memory footprint

## Image Tags

Images are tagged based on the event:

| Event | Tag Format | Example |
|-------|-----------|---------|
| Push to main | `{quant}-latest` | `UD-IQ4_XS-latest` |
| Version tag | `{version}` | `1.0.0` |
| Commit SHA | `{quant}-{sha}` | `UD-IQ4_XS-abc1234` |
| PR | `pr-{number}` | `pr-42` |

## Pulling Images

After the workflow completes, pull images from Docker Hub:

```bash
# Latest default quantization
docker pull mrtarantoga/qwen4-llamacpp-cpu:UD-IQ4_XS-latest

# Specific version
docker pull mrtarantoga/qwen4-llamacpp-cpu:1.0.0

# Specific commit
docker pull mrtarantoga/qwen4-llamacpp-cpu:UD-IQ4_XS-abc1234def567
```

## Manual Workflow Trigger

To manually trigger a build with a specific quantization:

1. Go to **Actions** tab in your repository
2. Select **Build and Push Docker Image** workflow
3. Click **Run workflow**
4. Choose quantization from dropdown (optional)
5. Click **Run workflow**

## Build Time Estimates

First build (no cache):
- **Model download**: ~10-15 minutes per variant (~32 GB)
- **llama.cpp compilation**: ~5-10 minutes
- **Total**: ~45-60 minutes for all three variants in parallel

Subsequent builds (with cache):
- **Model layer cached**: Instant
- **Code changes only**: ~10-15 minutes

## Caching

The workflow uses GitHub Actions cache to speed up builds:
- Model layers are cached across runs
- llama.cpp build artifacts are cached
- Cache is scoped per branch and quantization variant

To clear cache:
1. Go to **Settings** → **Actions** → **Caches**
2. Delete caches for this repository

## Troubleshooting

### Build fails with "denied" error

- Verify `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` are correct
- Check that the token has **Write** permissions
- Ensure the Docker Hub repository exists (or enable auto-create)

### Build times out

- Model download can take 10-15 minutes on slow connections
- Increase timeout in workflow if needed (default is 360 minutes)
- Check GitHub Actions status: https://www.githubstatus.com/

### Cache not working

- Cache is limited to 10 GB per repository
- Large model files may exceed cache limits
- Consider using a registry-based cache instead

## Cost Considerations

GitHub Actions free tier:
- **2,000 minutes/month** for private repos
- **Unlimited minutes** for public repos

This workflow uses ~45-60 minutes per full build (all variants).
With caching, subsequent builds use ~10-15 minutes.

Docker Hub:
- **Free tier**: Unlimited pulls, limited pushes
- **Private repos**: Require paid plan
- **Public repos**: Free unlimited pulls