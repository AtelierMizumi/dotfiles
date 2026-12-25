# Choosing niri's render GPU (hybrid Intel + NVIDIA laptop)

niri composites on one GPU. A monitor wired to the other GPU gets a cross-GPU copy (extra latency).
On this laptop (Intel Iris Xe drives eDP-1, RTX 3050 drives HDMI-A-1):

| niri renders on | HDMI-A-1 | eDP-1 |
|---|---|---|
| NVIDIA | direct | copied |
| Intel | copied | direct |

DRM node numbers can change. Use `status` to see the current vendor-to-node mapping.

## How it is wired

`config.kdl` includes `include optional=true "gpu.kdl"`. `gpu.kdl` is generated (never stowed) under `${XDG_CONFIG_HOME:-~/.config}/niri/`, and holds `debug { render-drm-device ... }`. A missing file means niri picks its default.

## Usage

```
scripts/niri-render-gpu status          # list detected render nodes and show the configured override
scripts/niri-render-gpu nvidia          # write gpu.kdl for the NVIDIA node
scripts/niri-render-gpu intel
scripts/niri-render-gpu default         # clear the override in gpu.kdl
```

The helper checks the resulting config with `niri validate` and rolls back on failure.
Changing direction needs a niri re-login. Run the game on the same GPU niri renders on
(`OSU_GPU=auto` in the osu wrappers does this), otherwise the game's frames are copied across GPUs.

## Rollback

`niri-render-gpu default`, re-login. The original config is untouched apart from the single include line.
