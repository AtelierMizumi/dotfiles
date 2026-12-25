# Clean Voice Mic: Own-Voice Gate, Whisper Cases, and a CPU-Safe Architecture

Follow-up to [pipewire-virtual-mic.md](pipewire-virtual-mic.md). That doc covers the DSP chain and says a
DeepFilterNet-style chain removes noise but keeps other people's speech. This doc studies how to keep only the
owner's voice, in four speaking conditions, without freezing the desktop under load.

Researched 2026-11-29. Figures marked **(est.)** are estimates to be measured on this host, not published results.

## 0. Problem statement

Four speaking conditions must be handled:

| # | Condition | Level at mic | Spectral character | Main risk |
|---|---|---|---|---|
| A | Normal voice, facing the **laptop mic** | high SNR, direct path | full harmonics | easiest case |
| B | Normal voice, facing the **external monitor** (away from mic) | 6–15 dB lower (est.), more reverb, HF roll-off | harmonics present, HF weaker | own voice may be rejected as "other" |
| C | **Whisper**, facing the laptop mic | low energy, breathy, few harmonics | unvoiced-dominant | enrollment mismatch; speaker verification degrades strongly |
| D | **Whisper**, facing the external monitor | lowest level, reverb | weakest | both problems at once |

Roommates are the rejection target. They may be louder than B/D, so a level-only gate fails.

## 1. Research findings that drive the design

- **Whisper degrades speaker verification a lot.** Vocal-effort mismatch is a known cause. One study reports
  accuracy falling from 94.7 % (normal) to 44.7 % with shouted speech in an earlier setup
  ([Universidad de Zaragoza, vocal effort study](https://zaguan.unizar.es/record/148274/files/texto_completo.pdf)).
  A 2026 arXiv paper evaluates ECAPA-TDNN and ReDimNet on whispered speech and finds that noise hurts whispered
  trials more than normal ones ([arXiv 2604.20229](https://arxiv.org/abs/2604.20229)).
- **Mixed enrollment and mixed training help.** Sarria Paja's thesis shows that mixing normal and whispered data
  in model training, and using whispered enrollment, improves whispered verification without severely hurting
  normal speech ([INRS thesis, 2017](https://espace.inrs.ca/id/eprint/6539/1/Sarria%20Paja%2C%20Milton%20Orlando_2017.pdf)).
  Degradation is also uneven across speakers ([Fan & Hansen, IEEE ASLP 2011](https://personal.utdallas.edu/~jxh052100/Publications/JP-75-IEEE-ASLP-Fan-Hansen-Whisper-SID-July2011.pdf)).
  **Design consequence:** enroll two profiles, *normal* and *whisper*, and match against both.
- **Speech enhancement can over-suppress.** DeepFilterNet's attenuation limit is the documented knob for how much
  the model changes quiet material. EasyEffects documents 70–80 dB as a balanced default
  ([Deep Noise Remover](https://wwmm.github.io/easyeffects/deepfilternet.html)). Over-suppression of target speech
  is a recognized issue ([DPDFNet, arXiv 2512.16420](https://arxiv.org/pdf/2512.16420)). I did not find a source
  that confirms whisper-specific suppression by DeepFilterNet. **Design consequence:** run the verifier on the
  *pre-DFN* signal, so enhancement cannot hide the owner's voice from the decision.
- **Per-chunk speech detection is very cheap.** Silero VAD (ONNX) is reported at under 1 ms per 32 ms chunk on
  one CPU thread by its maintainers; an independent run measured about 220–240 µs median with a 4.5 ms worst
  case ([PyPI silero-vad](https://pypi.org/project/silero-vad/), [DEV Community benchmark](https://dev.to/kiarina/extracting-speech-segments-with-silero-vad-and-onnx-runtime-3h8a)).
  The tail matters for a real-time budget.
- **Speaker embeddings on CPU are cheap if run per window, not per frame.** A community ONNX ECAPA-TDNN (192-dim)
  embedded six utterances in 0.114 s on a Mac Studio, RTF ≈ 0.008 ([DEV Community](https://dev.to/kiarina/grouping-utterances-by-speaker-with-ecapa-tdnn-and-onnx-runtime-411b)).
  A WeSpeaker ResNet34 ONNX model showed 48 ms CPU latency per chunk in one issue ([diart #225](https://www.github.com/juanmc2005/diart/issues/225)).
  Embedding every 1–1.5 s of speech is therefore a small load, not a continuous one.
- **Streaming target-speaker extraction exists but is heavier.** SpeakerBeam-SS reports a 78 % RTF reduction versus
  causal Conv-TasNet TSE and notes that Conv-TasNet TSE cannot run in real time on general CPUs
  ([arXiv 2407.01857](https://arxiv.org/abs/2407.01857); the search summary attributes this to SpeakerBeam-SS, but I did not open the paper to confirm it). TargetVoice (Interspeech 2025) reports 10 ms
  latency on edge hardware ([Interspeech 2025 pallala25](https://www.isca-archive.org/interspeech_2025/pallala25_interspeech.pdf)).
  StarTSE is GPU-based (RTF 0.248 on an RTX 4090) and is not a CPU option ([arXiv 2604.19635](https://arxiv.org/pdf/2604.19635)).
  **Design consequence:** keep TSE as a phase-2 option. Phase 1 is a verification gate.
- **Realtime threads can freeze the desktop.** PipeWire's default realtime settings have been reported to freeze
  X for about a second under high CPU load ([Arch FS#69859](https://bugs.archlinux.org/task/69859)). A complex
  filter chain can cross a point of no return and cause xruns ([PipeWire #1681](https://gitlab.freedesktop.org/pipewire/pipewire/-/issues/1681)).
  The rt module has time limits (`rt.time.soft` / `rt.time.hard`) that exist to prevent full-system lockups
  ([libpipewire-module-rt(7)](https://man.archlinux.org/man/extra/pipewire/libpipewire-module-rt.7.en)).
  **Design consequence:** ML must never run on the PipeWire RT thread.

## 2. Local baseline (measured on this host)

- CPU: 16 threads (i5-12500H class per the existing doc). RAM 31 GiB, 22 GiB used at snapshot.
- Load average at snapshot: 9.6 / 9.1 / 8.7 on 16 threads, with Azur Lane (~80 % CPU), Discord (~53 %),
  a browser content process (~46 %), and PipeWire (~44 %). **The gate must assume a busy desktop, not an idle one.**
- Current chain: `hpf → deepfilter (LADSPA, RT-blocking run()) → expander → EQ → compressor → limiter`,
  `node.latency = 1024/48000`, and a 4-frame slack floor (+40 ms) added after an underrun/panic incident
  (see [pipewire-virtual-mic.md §6](pipewire-virtual-mic.md)). The incident was caused by a blocking inference
  call inside the RT graph. That is the same failure mode that freezes the desktop, so the new design must
  not repeat it.

## 3. Architecture options

### Option 1 (recommended): VAD → gated DFN → verifier, ML outside the RT graph

```
physical mic
   │
   ▼
[PipeWire capture node, RT, cheap DSP only: HPF + level meter]   ← stays in graph
   │  (ring buffer, fixed size, non-blocking)
   ▼
[ML worker process, non-RT, nice/IO-idle, CPU-capped]
   ├─ Silero VAD          every 32 ms         (≈0.2–1 ms)  → speech?
   ├─ if speech: DFN      only on speech frames (est. 30–50 % duty in dorm use)
   ├─ if speech: embed    every 2–3 s of speech on pre-DFN audio (real ECAPA ≈ 183 ms per 1.5 s window)
   │                      score vs. normal + whisper profiles → open/close gate
   ▼
[gate: 300 ms hangover, 20 ms attack/release, −30 dB floor, not hard mute]
   │  (ring buffer, non-blocking)
   ▼
[PipeWire playback node "Clean Voice Mic", Audio/Source]          ← stays in graph
```

Why this option:
- **Freeze-safe.** The RT graph only moves samples. If the worker is late, the ring buffer drains and a watchdog
  switches the output to a fallback (see §4). No blocking call sits on a PipeWire thread.
- **CPU-cheap.** VAD runs continuously but costs about 1 ms per 32 ms. Heavy work (DFN, embedding) runs only on
  speech, and embedding runs once per 2–3 s of speech. Measured (§8): VAD under 1 % of a core, real ECAPA about
  5–8 % at that cadence, and DFN 50–75 % whenever it runs. Gating DFN to speech is the main saving.
- **Handles all four conditions** with two profiles and a level-normalized verifier (§5).
- **Phase-2 path.** The gate output can later be swapped for a TSE model on the same worker, without changing the
  PipeWire graph.

### Option 2: Keep everything in the PipeWire graph (LADSPA/LV2 only)

Use the existing LADSPA DFN plus LSP gate nodes, with no ML verifier. This is the lowest-risk option for freezes,
but it cannot reject another human voice. It only covers noise and level. Good as the fallback layer inside Option 1,
not as the answer to the question.

### Option 3: Full TSE model in-graph or in a single RT-coupled process

Best separation quality, but needs a streaming TSE model that runs in real time on CPU. The options above are
GPU-only or edge-hardware claims, and I could not confirm a CPU-real-time model that is packaged for Arch. Higher
freeze risk. Not recommended now.

**Recommendation: Option 1.** It is the only option that both rejects roommates and keeps the RT graph free of ML.

## 4. Freeze-proofing and CPU control

### 4.1 Process and scheduling

- ML worker runs as a normal (non-RT) user process, with `Nice=10`, `IOSchedulingClass=idle`, and a systemd
  user unit with `CPUWeight=20` (lower than the desktop and games) and `CPUQuota=50%` as a hard ceiling. These are
  the standard cgroup v2 knobs. I did not find a source that confirms their behavior under PipeWire specifically, so
  test them.
- Keep PipeWire's own RT threads on the default rtkit/portal path. Do not raise the worker's priority.
- Pin the worker to E-cores (on a 12500H-class CPU, logical CPUs 8–15) with `CPUAffinity=` so that the game
  and desktop keep the P-cores. The existing doc already records HT-sibling contention on P-cores 0–7.
- ONNX Runtime: `intra_op_num_threads=1`, `inter_op_num_threads=1` per model. One core, not sixteen.
- Keep the graph's `node.latency` and `min-quantum` settings from `10-osu-lowlatency.conf` unchanged.

### 4.2 Watchdog and degradation tiers

The worker reports its per-window processing time to the gate. The gate picks a tier from measured health, not
from a fixed schedule:

| Tier | Active stages | When |
|---|---|---|
| T0 full | VAD + DFN + verifier | worker keeps up, CPU PSI low |
| T1 | VAD + verifier (DFN bypassed) | DFN frame time > 50 % of its budget, or `/proc/pressure/cpu` "some" avg10 > threshold |
| T2 | VAD + energy gate only | verifier window late twice in a row |
| T3 bypass | raw signal through PipeWire DSP chain | worker dead or ring buffer underflow > 200 ms |

Fail-safe default: **T3 is "pass through the existing chain," not "silence."** A silent mic during a call is worse
than a noisy one. Roommate-rejection is best-effort; availability comes first.

Pressure signal: read `/proc/pressure/cpu` (PSI). Under load (this host's load average is already about 9),
PSI shows whether tasks are actually waiting, which the load average does not.

### 4.3 Latency budget

- Current chain: `node.latency` 21.3 ms + 4-frame DFN slack (+40 ms worst case).
- Gate adds hangover (not latency: applied on the release side) and a decision lag of about 0 for opening if the
  gate opens on the first speech frames. The verifier needs about 1.0–1.5 s of speech before its first decision,
  so the first word may pass un-verified or be clipped. Mitigate with a pre-roll buffer of 300–500 ms and open the
  gate on VAD alone for the first window, then verify.
- Target: under 100 ms end to end, which is acceptable for voice chat.

## 5. Scenario handling

### 5.1 Verifier input normalization

Distance and orientation change the level by 6–15 dB (est.). Before the embedding, normalize each window to a fixed
RMS (about −26 dBFS) with a simple gain, and compute the embedding on that. Do not feed the raw level to the
model. This removes most of the "facing away" penalty before any model change.

### 5.2 Enrollment: four recordings, two profiles

Record the owner, about 30–60 s per condition, with a short script that prompts each condition:

1. Normal voice, facing the laptop mic (profile **normal**).
2. Normal voice, facing the external monitor (profile **normal**, away-set).
3. Whisper, facing the laptop mic (profile **whisper**).
4. Whisper, facing the external monitor (profile **whisper**, away-set).

Store each as a mean embedding plus a spread (std per dimension, or 5–10 sub-centroids). Match a window against
all profiles and use the maximum score. Do not average normal and whisper into one centroid, because that pulls the
centroid away from both.

### 5.3 Thresholds

- Threshold is per profile. Calibrate on held-out own-voice clips and on roommate clips, targeting a false-reject
  rate below about 5 % for the owner and a false-accept rate below about 2 % for roommates. Run calibration once with
  the roommates present, then once with them absent.
- Whisper profile threshold is set lower (more permissive) because whisper scores are lower on average for the owner
  too, per the vocal-effort findings above.
- Re-enroll after a mic change (DMIC ↔ 3.5 mm ↔ USB) or a large move of the desk. Channel mismatch is the largest
  practical source of error.

### 5.4 Gate behavior

- Gate open: unity gain (after the existing compressor and limiter).
- Gate closed: −30 dB, not silence, so pauses sound natural and transitions are smooth.
- Overlapping speech (owner and roommate together): the gate follows the window score. Expect this case to fail
  partially. Verification gating cannot separate simultaneous voices. That needs Option 3.

## 6. Measurement plan (before any install)

1. **Per-stage cost:** `pw-top` for the filter node BUSY, and CPU time of the worker from `/proc/<pid>/stat` under
   the desktop load you actually have (Azur Lane + Discord + browser).
2. **Verifier accuracy:** 4 conditions × (owner, roommate) × 20 clips each, scored offline. Report
   false-accept and false-reject per condition.
3. **Freeze test:** run a CPU-saturating load (`stress-ng --cpu 16` in a separate user slice, only with the user's
   OK) while recording. Pass criteria: no xruns in PipeWire logs, desktop frame stalls under 100 ms, and the
   watchdog switches tiers within 1 s.
4. **Whisper check:** record each condition at the level you actually use. Do not rely on the estimates in this doc.

Use `scripts/mic-filter.sh test` as the A/B harness, extended with a condition label.

## 7. Open risks

- Verifier accuracy on whisper is the weakest link. The literature confirms the degradation but not a
  guaranteed fix. Expect to tune per user.
- Roommate speech may be closer and louder than the owner's voice in the away condition. Verification works on
  speaker identity, not level, so this should be fine in principle. Measure it.
- The 4-frame DFN slack floor from the incident adds latency that compounds with the gate's pre-roll. Revisit
  the floor once the DFN duty cycle is gated.
- All CPU figures marked (est.) must be replaced with measurements.

## 8. Measurements (2026-11-29, this host, under live desktop load)

Load during measurement: CPU pressure `some avg10` 18–56 %, `full` 0 %. Discord was capturing from the mic.
Benchmarks used scratch venvs and random or synthetic input; nothing was installed system-wide.

| Stage | Measured | Setup | Source |
|---|---|---|---|
| Current chain (DFN + LSP nodes), filter-chain RT thread `547669` | **45–76 % of one core** while a client records | `pipewire -c filter-chain.conf`, `top -H` samples | live |
| Same process, earlier sample | 44 % (ps average) | `ps` | live |
| Silero VAD (torch, 32 ms chunk @16 kHz) | median 195 µs, p95 393 µs, p99 674 µs, max 66 ms (one outlier); **0.8 % of one core** | 1 thread, 60 s synthetic audio, 1874 chunks | `scratchpad/bench/bench_vad.py` |
| **Real ECAPA-TDNN** (`speechbrain/spkrec-ecapa-voxceleb`, 22.2 M params, 192-d), 1.5 s window | median **183 ms**, p95 **391 ms**, max 412 ms; **~15 % of one core if run every 1.25 s** | 1 thread, fp32 torch via SpeechBrain, pretrained weights (83 MB) | `scratchpad/bench/bench_ecapa_real.py` |
| ECAPA-sized proxy (6.0 M params, random weights), earlier estimate | median 47 ms | superseded by the real model above; it underestimated by ~4× | `scratchpad/bench/bench_ecapa_proxy.py` |
| pw-top BUSY of `clean_voice_mic` node | 149 µs of a 1024-frame quantum | does not include the DFN worker cost | live |

Journal since boot (this session): 1345 "Underrun detected" lines, 1118 panic lines in total; the last hour had
**44 underrun lines and 0 panics**. The underruns are still happening under load.

What these numbers say:
- **The existing DFN chain is the largest CPU cost by far**, about 50–75 % of one core whenever a client records,
  and it runs on silence too. The gate design in §3 is worth it mainly because it stops DFN from running on silence.
- **VAD is negligible** (<1 % of one core). Running it continuously is fine.
- **The verifier is more expensive than the proxy suggested.** The real ECAPA-TDNN takes about 183 ms per 1.5 s
  window on one thread (p95 391 ms), roughly 15 % of one core if run every 1.25 s. Running it every 2–3 s while
  speech is present brings this to roughly 5–8 %. Latency per decision is about 0.2–0.4 s, which fits the
  pre-roll budget in §4.3.
- **Projected total when speaking:** DFN (50–75 %, unchanged unless gated) + VAD (<1 %) + verifier (5–8 % at a
  2–3 s cadence) ≈ 60–85 % of one core. Gating DFN to speech only is therefore the most important change. The
  verifier is the second-largest cost and the first candidate to shrink (ONNX Runtime, a smaller model, or a
  longer cadence).
- **Not measured yet:** ONNX Runtime speed for this model, DFN cost in isolation (it shares the RT thread with the
  rest of the chain), and whether the speaker-quality results in §5 hold on this mic.

## 9. CPU budget revision (2026-11-29)

No numeric CPU requirement for this feature exists in the repo. The budget below is a proposal to confirm:
**added CPU ≤ 5 % of one core on average, ≤ 15 % at peak, added latency ≤ 100 ms, no ML on the PipeWire RT thread.**

Additional measurements (scratch venv, 1 thread):

| Candidate | Cost | Notes |
|---|---|---|
| ECAPA torch fp32 (real, §8) | 183 ms median per 1.5 s window | baseline |
| ECAPA ONNX fp32 (same weights) | 159 ms median, p95 493 ms | small gain; p95 is noisy |
| ECAPA ONNX int8, dynamic quantization | 240 ms median, slower | cosine vs fp32 = 0.996; dynamic quant does not help the conv-heavy graph |
| RNNoise (system `librnnoise` 0.4.1, via ctypes) | **92 µs per 10 ms frame, 1.0 % of one core always on** | replaces DFN; quality is lower per the earlier doc (§2), not measured here |
| DFN (current chain) | 50–75 % of one core whenever recording | unchanged |

Projection (speaking duty ≈ 40 %, to be measured):

| Design | Average | Peak (while speaking) | Meets budget? |
|---|---|---|---|
| DFN gated to speech + ECAPA every 3 s | ~26 % | ~60–70 % | no |
| **RNNoise always on + ECAPA (1.5 s window, every 3 s, speech only)** | **~3 %** | **~6 %** | **yes** |
| RNNoise + ECAPA, 1.0 s window | ~2 % | ~4 % | yes, verifier accuracy unmeasured |

**Recommendation:** replace DFN with RNNoise and keep the ECAPA verifier at a 3 s cadence, speech only. This is the
only candidate in the table that fits the proposed budget. The cost is noise-suppression quality, which needs an
A/B listen test. Keep DFN as an opt-in tier if RNNoise is not clean enough.

**Decision (2026-11-29, approved by owner):** adopt this budget and the RNNoise + ECAPA direction. The live
filter chain is unchanged until an A/B listening test passes. Next step: record the four speaking conditions
(normal/whisper × laptop/external monitor) and compare RNNoise against the current DFN output offline.

## 10. Offline A/B result: RNNoise vs DFN (2026-11-30)

Recording: raw physical mic `Mic1` (not the filtered source), 139.9 s, 48 kHz mono. Segments: 0–30 s normal/laptop,
30–60 s normal/monitor, 60–90 s whisper/laptop, 90–120 s whisper/monitor. Processing: offline, same file, same
process. Script: `scratchpad/ab/process_ab.py`.

| Measure | RNNoise | DFN (LADSPA, current settings) |
|---|---|---|
| CPU for 139.9 s of audio | **0.94 % of one core** | **58.4 % of one core** |
| Quiet-frame level p10 (dBFS), raw is about −53 | about −110 to −134 (digital silence) | about −84 to −86 |
| Speech-frame level p90 (dBFS), raw is −40 to −46 | −45 to −49 | −44 to −47 |

Caveats:
- RNNoise drives quiet frames to digital silence. Speech level is kept, but this can sound like gating or pumping.
  Listen for it before accepting RNNoise.
- The DFN run printed underrun and panic warnings (RTF 1.07–1.13) because the machine was under load. Those
  blocks may be affected, so the DFN numbers are less reliable than the CPU figure.
- These are level statistics only. They do not measure intelligibility, and they do not measure roommate
  rejection. Listening test is still required.

Files for listening: `scratchpad/ab/raw_ab.wav`, `scratchpad/ab/rnnoise.wav`, `scratchpad/ab/dfn.wav`.

## References

- [pipewire-virtual-mic.md](pipewire-virtual-mic.md): existing chain, osu! constraints, and the panic incident.
- [Universidad de Zaragoza, vocal effort and speaker verification](https://zaguan.unizar.es/record/148274/files/texto_completo.pdf)
- [arXiv 2604.20229, Enhancing speaker verification with whispered speech](https://arxiv.org/abs/2604.20229)
- [INRS thesis, Sarria Paja 2017](https://espace.inrs.ca/id/eprint/6539/1/Sarria%20Paja%2C%20Milton%20Orlando_2017.pdf)
- [Fan & Hansen, IEEE ASLP 2011 (whisper SID)](https://personal.utdallas.edu/~jxh052100/Publications/JP-75-IEEE-ASLP-Fan-Hansen-Whisper-SID-July2011.pdf)
- [silero-vad on PyPI](https://pypi.org/project/silero-vad/)
- [WeSpeaker runtime docs](https://wenet-e2e.github.io/wespeaker/runtime.html)
- [DPDFNet, arXiv 2512.16420](https://arxiv.org/pdf/2512.16420)
- [SpeakerBeam-SS, arXiv 2407.01857](https://arxiv.org/abs/2407.01857)
- [TargetVoice, Interspeech 2025](https://www.isca-archive.org/interspeech_2025/pallala25_interspeech.pdf)
- [StarTSE, arXiv 2604.19635](https://arxiv.org/pdf/2604.19635)
- [Arch bug FS#69859, realtime freeze](https://bugs.archlinux.org/task/69859)
- [PipeWire #1681, filter-chain xruns](https://gitlab.freedesktop.org/pipewire/pipewire/-/issues/1681)
- [libpipewire-module-rt(7)](https://man.archlinux.org/man/extra/pipewire/libpipewire-module-rt.7.en)
