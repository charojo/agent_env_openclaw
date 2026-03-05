# GPU Optimization Guide

This guide explains how to manage and monitor GPUs for use with vLLM in this project.

## Monitoring NVIDIA GPU VRAM

The `dist/scripts/monitor.sh` script now automatically includes NVIDIA VRAM usage. You can also monitor it manually using:

```bash
nvidia-smi -l 1
```

Or for a more detailed view:
```bash
nvidia-smi --query-gpu=timestamp,name,memory.total,memory.free,memory.used --format=csv -l 1
```

## Dedicating NVIDIA GPU to vLLM

The `docker-compose.yml` is already configured to request all NVIDIA GPUs for the `vllm` service:

```yaml
deploy:
  resources:
    reservations:
      devices:
        - driver: nvidia
          count: all
          capabilities: [gpu]
```

## Deep Optimization: Dedicating NVIDIA to vLLM

To free up every possible megabyte of VRAM for larger context windows, you should tell Windows to ignore the NVIDIA GPU for everything except vLLM.

### 1. Windows Graphics Settings (The Most Effective Fix)
Windows can force specific apps (like Chrome, Visual Studio Code, or the Terminal itself) to use the **Intel Integrated Graphics** (Power Saving) instead of the NVIDIA card.

1.  Open **Settings** > **System** > **Display** > **Graphics**.
2.  Find your most used apps (Chrome, Edge, VS Code, Discord).
3.  Click on each, select **Options**, and choose **Power Saving** (Intel GPU).
4.  **Restart** the specific app for the change to take effect.

### 2. Laptop "Mux Switch" or "Hybrid Mode"
Since you are on an MSI laptop, look for the **MSI Center** (or Dragon Center) software.
- Ensure you are in **"MSI Hybrid Graphics Mode"** or **"Optimus"**.
- Do **NOT** use "Discrete Graphics Mode", as that forces the NVIDIA GPU to handle the laptop display entirely, eating up ~0.5 - 1.0 GB of VRAM.

### 3. External Monitors
On many laptops, the HDMI or Type-C (DisplayPort) ports are wired directly to the NVIDIA GPU.
- If you have an external monitor plugged in, try unplugging it or plugging it into a different port (if one is wired to the Intel iGPU) to see if VRAM usage drops.

### 4. WSL2 Memory Reclamation
Sometimes WSL2 holds onto GPU memory even after a container stops.
- Run `wsl --shutdown` in PowerShell to completely reset the environment and free up leaked VRAM before starting OpenClaw again.

### vLLM Memory Management

You can tune how much VRAM vLLM reserves in `vllm` service command:

- `--gpu-memory-utilization 0.85`: Reserves 85% of available VRAM. Increase this if you want to squeeze more out of the 8GB card.
- `--max-model-len 1024`: Lowering this reduces memory footprint.

## VRAM Attribution (vLLM vs Other)

In WSL, `nvidia-smi` may report `N/A` for "GPU Memory Usage" in the process table. This is a common limitation of NVIDIA drivers in WSL2.

### How to verify vLLM's internal usage:
vLLM pre-allocates memory on startup. You can see exactly how much it took by checking the logs:

```bash
docker compose -f dist/compose/docker-compose.yml logs vllm | grep -i "memory"
```

Look for lines like:
- `Model loading took X.X GiB memory`: This is for the model weights.
- `Available KV cache memory: X.X GiB`: This is the pool reserved for context/tokens.

The **total VRAM usage** effectively becomes `Weights + KV Cache`. Because of the `--gpu-memory-utilization 0.85` setting, vLLM will intentionally "hog" 85% of your card's total VRAM to ensure it has enough room for the KV cache without being interrupted by other processes.
