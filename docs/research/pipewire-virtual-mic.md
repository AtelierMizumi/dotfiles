# PipeWire Virtual Microphone: Noise Suppression & Voice Processing

Architectural research for building a headless, low-latency, system-wide virtual microphone (`Clean Voice Mic`) on Arch Linux + PipeWire for a noisy shared dorm room (multiple fans, wind, door slams) while preserving quiet natural speech and protecting an existing `osu!` low-latency audio configuration.

Researched 2026-11-25. Link labels are defined at the bottom of the file.

## 0. Source quality

- **Primary code & binary inspection on target host**: LADSPA port descriptors from `analyseplugin /usr/lib/ladspa/libdeep_filter_ladspa.so` (`deepfilternet-ladspa 0.5.6-1.1`), LV2 TTL definitions under `/usr/lib/lv2/lsp-plugins.lv2/` (`lsp-plugins-lv2 1.2.37-1.1`), PipeWire example configs under `/usr/share/pipewire/filter-chain/`, and WirePlumber 0.5.19 Lua policy scripts (`/usr/share/wireplumber/scripts/lib/filter-utils.lua`, `linking/get-filter-from-target.lua`, `linking/find-filter-target.lua`). Strongest ground-truth sources for exact port names, types, and routing semantics.
- **Upstream project documentation & papers**: `Rikorose/DeepFilterNet` repository and DeepFilterNet2/3 papers [dfn-repo] [dfn2-paper] [dfn3-paper]; PipeWire `filter-chain` and WirePlumber Smart Filters documentation [pw-filter-chain] [wp-smart-filters]; `werman/noise-suppression-for-voice` (RNNoise LADSPA) [rnnoise-plugin]; `wwmm/easyeffects` Deep Noise Remover docs [easyeffects-dfn].
- **Target speaker extraction (voiceprint) literature**: Academic & research prototypes (`pDeepFilterNet2`, `ECAPA-TDNN`, `Multi-Target-Speaker-Extraction`) [pdfn2-paper] [mtse-repo]. Treated as architectural context; no production LADSPA/LV2 plugin exists in Arch/PipeWire repositories as of 2026-11.

## 1. Host machine & existing audio constraints

Verified directly on the host before design:

- **Hardware**: Acer Nitro 5 AN515-58 — Intel Core i5-12500H (16 threads) + NVIDIA RTX 3050 Mobile (`nvidia-prime`), Realtek ALC287 (`sof-hda-dsp` DMIC + 3.5 mm stereo mic).
- **Audio stack**: PipeWire `1.6.11` + WirePlumber `0.5.19`.
- **Existing `osu!` low-latency tuning**:
  - `~/.config/pipewire/pipewire.conf.d/10-osu-lowlatency.conf` sets `default.clock.rate = 48000`, `default.clock.quantum = 128` (2.67 ms), `default.clock.min-quantum = 64` (1.33 ms), `default.clock.max-quantum = 1024`.
  - `~/.config/wireplumber/wireplumber.conf.d/52-osu-lowlatency.conf` disables suspend/pause-on-idle for `~alsa_output.*` and tunes PCI HDA period size (`128`) without constraining USB DACs.
- **Implication**: The virtual mic graph **must** leave `10-osu-lowlatency.conf` and WirePlumber `52-osu-lowlatency.conf` untouched, run with `node.passive = true` (zero CPU / zero graph load when no app records), and decouple mic quantum via `node.latency = "1024/48000"` (21.33 ms, matching the DMIC ALSA period size `1024` and `default.clock.max-quantum = 1024`). Without `node.latency`, running DeepFilterNet's 480-sample (10 ms) neural inference burst inside a 128-sample (2.67 ms) `osu!` cycle causes `deep_filter_ladspa` underruns (`RTF > 1.5`). Because capture and playback hardware nodes are separate PipeWire graph drivers, setting `node.latency = "1024/48000"` on the mic filter leaves HDMI/DAC output at `quantum = 128`.

## 2. Noise suppression engine comparison

| Engine | Bandwidth & Architecture | Algorithmic Latency | CPU Cost (modern x86_64) | Dorm-room quality & Linux fit |
|---|---|---|---|---|
| **DeepFilterNet3** (`deepfilternet-ladspa 0.5.6`) [dfn-repo] [dfn3-paper] | 48 kHz full-band ERB + Deep Filtering (Rust / `tract`) | ~20 ms base STFT (~20–40 ms total) | ~4–19% of 1 core (RTF ~0.04–0.19) | Best open-source clarity on non-stationary noise (fans, wind, keyboard, doors) without 16 kHz muffling; native LADSPA `deep_filter_mono` in Arch `extra`. |
| **RNNoise** (`noise-suppression-for-voice 1.22`) [rnnoise-plugin] | 16 kHz feature bands / GRU (C) | ~10 ms | <1–2% of 1 core | Ultra-lightweight, but prone to bubbling artifacts and muffled consonants when suppressing multi-fan/wind dorm noise. |
| **Krisp** (Discord built-in) | 48 kHz proprietary DNN | ~5–20 ms | Low–moderate (closed binary) | Strong suppression, but locked inside Discord; no system-wide Linux PipeWire plugin, and its aggressive VAD clips quiet speech starts. |
| **Target Speaker Extraction** (`pDeepFilterNet2` / `ECAPA-TDNN`) [pdfn2-paper] [mtse-repo] | Speaker-conditioned neural separation | ~32–200 ms depending on windowing | High (Python/ONNX daemon) | Only needed to reject loud *competing human voices* directly next to the mic. No native LADSPA/LV2 PipeWire plugin; deferred unless background chatter becomes a requirement. |

**Decision**: Use **DeepFilterNet3 (`deep_filter_mono`)** via Arch's official `deepfilternet-ladspa` package inside PipeWire's native `libpipewire-module-filter-chain`. On i5-12500H, running on CPU avoids waking the NVIDIA dGPU and keeps inference strictly in-process with zero IPC hop.

## 3. Why a 7-stage DSP chain beats Discord Krisp + VAD for quiet speech

Discord combines noise suppression with a threshold-based Voice Activity Detector (VAD) and aggressive AGC. In a noisy dorm room when speaking quietly:

1. **VAD word-start clipping**: Hard VAD gates wait until energy crosses a high threshold above fan noise, chopping off soft Vietnamese/English onset consonants (`s`, `h`, `th`, `p`).
2. **Double processing distortion**: Running Discord/Zoom/Meet suppression on top of a denoised stream introduces phasey, watery artifacts.

The implemented 7-node chain solves both issues in order:

1. **`hpf` (`builtin: bq_highpass`, 85 Hz, Q 0.707)**: Strips sub-bass fan rumble, wind buffeting, and desk thumps *before* DeepFilterNet sees them, giving the neural model cleaner headroom.
2. **`deepfilter` (`ladspa: deep_filter_mono`)**: `Attenuation Limit (dB) = 100.0`, `Min processing threshold (dB) = -15.0`, `Post Filter Beta = 0.015`. Removes continuous fan/wind noise and transient clatter while preserving quiet vocal harmonics at 48 kHz.
3. **`expander` (`lv2: http://lsp-plug.in/plugins/lv2/expander_mono`)**: Replaces Discord's hard VAD gate with a **Downward Expander** (`em = 0`, `al = 0.005012` = `-46 dB`, `er = 2.5:1`, `kn = 0.354813` = `-9 dB` soft knee, `sla = 3.0 ms` lookahead, `at = 4.0 ms`, `hold = 180 ms`, `rt = 220 ms`). Instead of snapping abruptly to digital zero, pauses gently drop down so quiet word beginnings and breathy endings never clip.
4. **`eq_mud` (`builtin: bq_peaking`, 280 Hz, Q 1.2, -1.5 dB)**: Reduces laptop DMIC boxiness/chestiness.
5. **`eq_presence` (`builtin: bq_peaking`, 3200 Hz, Q 1.1, +2.0 dB)**: Enhances consonant intelligibility for quiet speech.
6. **`compressor` (`lv2: http://lsp-plug.in/plugins/lv2/compressor_mono`)**: `cm = 0` (Downward), `al = 0.063096` (`-24 dB`), `cr = 2.8:1`, `kn = 0.501187` (`-6 dB`), `at = 8 ms`, `rt = 140 ms`, `mk = 1.778279` (`+5 dB` makeup gain). Brings quiet natural speaking volume up to a consistent broadcast level.
7. **`limiter` (`lv2: http://lsp-plug.in/plugins/lv2/limiter_mono`)**: `mode = 0` (Herm Thin), `th = 0.891251` (`-1 dB`), **`boost = 0` (disabled)**, `alr = 1`, `lk = 3 ms`. Prevents sudden loud peaks (laughter or a loud door slam) from clipping without boosting silence.

### Critical LSP LV2 parameter pitfalls (verified in `.ttl` files)

Inspection of `/usr/lib/lv2/lsp-plugins.lv2/{expander,compressor,limiter}_mono.ttl` revealed two non-obvious defaults that break configs copied from generic guides:

- **Linear Gain (`G`) instead of dB**: Ports `al` (Attack threshold), `kn` (Knee), `mk` (Makeup gain), and `th` (Threshold) are declared in linear gain $G = 10^{\text{dB}/20}$ (`units:symbol "G"`), **not** decibels. Passing `-46` or `-24` directly is clamped to bounds (`0.001..1.0`).
- **Unsafe defaults**: `expander_mono` defaults to `em = 1` (**Upward** expander rather than Downward `0`), and `limiter_mono` defaults to `boost = 1` (auto gain boost toward threshold, which raises background floor). Both must be set explicitly (`em = 0`, `boost = 0`).

## 4. WirePlumber 0.5 Smart Filter routing (`Audio/Source`)

Verified in `/usr/share/wireplumber/scripts/lib/filter-utils.lua` and `linking/get-filter-from-target.lua`:

- Setting `filter.smart = true`, `filter.smart.name = "clean-voice-mic"`, `filter.smart.targetable = true` on `playback.props` (`media.class = "Audio/Source"`) without `filter.smart.target` registers `clean_voice_mic` as a **targetless default source filter** [wp-smart-filters].
- **Behavior**:
  1. Apps opening the **Default** microphone automatically get routed through `clean_voice_mic`, while `capture.clean_voice_mic` automatically binds to whichever physical mic is currently default (DMIC, 3.5 mm headset, USB, Bluetooth).
  2. Changing the system default physical mic switches the upstream input cleanly with zero manual `pw-link` commands and zero feedback loops.
  3. Because `filter.smart.targetable = true`, selecting `Clean Voice Mic` explicitly in an app works, and selecting a raw hardware mic directly in an app (or via `pw-record --target`) bypasses the filter for A/B comparison.
  4. `pw-metadata -n filters <id> filter.smart.disabled true|false` toggles the filter live without restarting PipeWire.

## 5. Mandatory application settings (avoid double-processing)

Once `Clean Voice Mic` is active, disable redundant client-side audio processing in each app:

- **Discord** (*Settings → Voice & Video*):
  - Input Device: `Default` (or `Clean Voice Mic`)
  - Input Profile: `Custom`
  - Noise Suppression: **None** (turn off Krisp / Standard)
  - Automatic Gain Control: **Off**
  - Echo Cancellation: **Off** (when wearing headphones; enable only if using speakers)
  - Input Sensitivity: Disable *Automatically determine input sensitivity* and pull the slider to the far left (`-99 dB`) so PipeWire's Expander handles gating without clipping quiet speech.
- **Zoom** (*Settings → Audio*):
  - Microphone: `Same as System` (or `Clean Voice Mic`)
  - Uncheck *Automatically adjust microphone volume*
  - Audio Profile: *Original sound for musicians* (if available, or set *Zoom background noise removal* to **Low**).
- **Google Meet / Microsoft Teams / Browser WebRTC**:
  - Microphone: `Default` / `Clean Voice Mic`
  - Disable *Noise cancellation* / *Voice isolation* in Meet/Teams settings when using headphones so WebRTC does not re-filter DeepFilterNet output.

## 6. Incident: `ladspa.rs: panic in Plugin::run suppressed` flood (2026-11-29)

**Symptom.** 1118 panic lines in the user journal on one boot, all from the isolated `pipewire -c filter-chain.conf` process. Each was preceded by `Underrun detected (RTF: 1–7)` and `Processing too slow! Please upgrade your CPU`.

**Mechanism.** This comes from `deepfilternet-ladspa` 0.5.6, `ladspa/src/lib.rs` `run()`:
- `run()` pushes the quantum into the input queue. It then sleep-polls on the PipeWire RT data thread until the worker thread has produced `sample_count` output samples.
- The plugin starts with 1 frame (480 samples) of zero slack.
- Each `run()` that takes longer than the quantum adds 480 samples of slack, which is +10 ms of mic latency.
- Slack shrinks by one frame only when more than 1000 calls (~21 s at quantum 1024) have passed since the last change and the current call has RTF < 0.5. Suspend and resume of the passive node never reset it.
- Once the slack reaches the sample rate (1 s), every further underrun hits `panic!`, which `ladspa.rs` catches and logs.
- The counts on this boot fit that model. There were 152 underruns before the first panic at 21:27:58 (`journalctl --user -b _PID=<pid> -o cat | awk '/panicked/{exit} /Underrun/{n++} END{print n}'`). So the slack reached 100 frames after about 52 shrink steps in the quiet gaps between bursts.

**Root cause.** With 1 frame of slack and `node.latency = 1024/48000`, each cycle has to wait for inference on 2–3 frames that arrived in that same cycle. On this machine the worker uses about 60% of a core (≈6 ms of CPU per 10 ms frame), so that wait is about 12–18 ms of a 21.3 ms budget. This is inferred from the CPU time, not measured. Any brief slowdown pushes it over and causes an underrun. Two kinds of slowdown were seen:
- HT-sibling contention on the P-cores (0–7).
- Package thermal throttling (`package_throttle_count` = 16573 on this boot).

**Ruled out:**
- *Sample rate or format*: the nodes ran F32P mono at 48000, and the plugin asserts the rate at instantiate.
- *Block size*: 1024 not being a multiple of 480 is handled by the queue, because the remainder is at most 479 samples, which is less than the 480 of initial slack.
- *Port mismatch*: the links and control names match the plugin.
- *Swap*: half of the process was in swap, but the worker thread had only 17 major faults in its whole lifetime.

**Fix.** Set `"Min Processing Buffer (frames)" = 4`. This is the floor below which the plugin will not shrink its slack. The floor does not raise the slack. It only stops the slack from shrinking below 4 frames once it has grown that far. 4 is the smallest value for which `4 × 480 − 479 ≥ 1024`, which means `run()` always finds a full quantum already queued.
- *Cost:* up to 40 ms more mic latency.
- *Caveat:* the plugin still starts at 1 frame. The slack grows only until the waits inside a cycle stop overrunning.
  - After the restart, 2 startup underruns took it to 3 frames, and it stays there because shrinking needs at least 5.
  - At 3 frames the worst cycle still waits for one frame (961 < 1024, about 6 ms, RTF about 0.3). That is well inside the budget.
- *Regression test:* `t_config_deepfilter_buffer_covers_quantum` in `tests/test_mic_filter.sh` derives the floor from `node.latency`.

**Result after the restart:**
- 2 underruns in the first 2 s, then 0 during about 2.5 min of active Discord capture.
- The panic count had already stopped at 1118 at 21:39, so a flat count alone proves nothing.
- The filter node's BUSY in `pw-top` was 55–212 µs (B/Q ≤ 0.01).

## References

- [dfn-repo]: https://github.com/Rikorose/DeepFilterNet
- [dfn2-paper]: https://arxiv.org/abs/2205.05474
- [dfn3-paper]: https://arxiv.org/abs/2305.08227
- [pw-filter-chain]: https://docs.pipewire.org/page_module_filter_chain.html
- [wp-smart-filters]: https://pipewire.pages.freedesktop.org/wireplumber/policies/smart_filters.html
- [rnnoise-plugin]: https://github.com/werman/noise-suppression-for-voice
- [easyeffects-dfn]: https://wwmm.github.io/easyeffects/deepfilternet/
- [pdfn2-paper]: https://arxiv.org/abs/2309.08256
- [mtse-repo]: https://github.com/alexpsz/Multi-Target-Speaker-Extraction
