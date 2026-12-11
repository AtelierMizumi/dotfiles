# Clean Voice Mic: voice enrollment and gate rollout (runbook, not yet built)

Status (2026-11-30): **not started**. The live chain is the DFN version from git HEAD (DeepFilterNet3, no own-voice gate).
RNNoise was tried and reverted because it removed the owner's voice and let roommates through. This runbook is the
plan to resume later. Design details and CPU numbers are in [clean-voice-mic-speaker-gate.md](clean-voice-mic-speaker-gate.md).

## 0. Ground rules

- Enroll **only the owner's voice**. Do not record roommates to enroll them. Roommate clips used for threshold
  calibration need their explicit consent, and they should be deleted after calibration.
- Keep all recordings and embeddings local. Put them under `$XDG_RUNTIME_DIR` or `~/.local/state/clean-voice-mic/`
  (private, 0700), never in the repo. Do not commit `*.wav` or embedding files.
- Do not change the live chain until the offline check in step 5 passes. Keep a backup of the working config
  (`git show HEAD:pipewire/.config/pipewire/filter-chain.conf.d/20-clean-voice-mic.conf`) before any change.

## 1. Enrollment recording (about 6 minutes, once)

Record the raw physical mic (`alsa_input...HiFi__Mic1__source`, not the filtered source). Speak naturally, with
the same content each time. Four conditions, 60 s each:

| Profile | Condition | Where to face |
|---|---|---|
| normal | normal voice | laptop mic |
| normal | normal voice | external monitor (away) |
| whisper | whisper, late-night volume | laptop mic |
| whisper | whisper, late-night volume | external monitor (away) |

Use the same room, same desk, same mic setup you use day to day. Record 2 takes per condition if time allows.

## 2. Embeddings

- Model: SpeechBrain ECAPA-TDNN `speechbrain/spkrec-ecapa-voxceleb` (83 MB, already downloaded to the scratchpad
  in the earlier session). Use CPU, one thread, and ONNX fp32 if it is faster on this host (measured 159 ms vs 183 ms
  per 1.5 s window).
- Split each take into 1.5 s windows with 0.5 s hop, skipping windows where VAD says silence.
- Normalize each window to about −26 dBFS RMS before embedding, so distance and orientation do not dominate.
- Store per profile: mean embedding (L2-normalized) and per-dimension std or 5–10 sub-centroids.

## 3. Thresholds

- Score each held-out own-voice window against all profiles (max cosine score).
- Choose the threshold per profile so that own-voice false reject is under about 5%.
- Whisper threshold is looser than normal, because whisper scores are lower for the owner too.
- Roommate false accept: measure only if a consenting roommate is recording; otherwise leave it as an open
  risk and rely on the own-voice test.

## 4. Gate design (what gets built)

Follow the architecture in §3 of the research doc: VAD gates everything, the verifier runs every 2–3 s while speech
is present, and the gate uses a 300 ms hangover with a −30 dB floor (not hard mute). Heavy work runs in a
non-RT worker process, never on the PipeWire RT thread. The worker has a watchdog that falls back to the
existing DFN chain when it misses its deadline.

## 5. Offline check before going live

1. Record 2 minutes of the four conditions, the same way as step 1, but as a separate test take.
2. Run the gate offline on that file. Check own-voice pass rate per condition (target ≥ 95%).
3. Listen to the output. Check for clipped word starts and for pumping in pauses.
4. Check CPU with the desktop under load (`pw-top`, and the worker PID in `top -H`). Target: ≤ 5% average,
   ≤ 15% peak, as proposed in §9 of the research doc.

Only after step 5 passes: wire the gate into the chain and restart the user PipeWire service.

## 6. Rollback

- Restore the DFN config: `git show HEAD:pipewire/.config/pipewire/filter-chain.conf.d/20-clean-voice-mic.conf > pipewire/.config/pipewire/filter-chain.conf.d/20-clean-voice-mic.conf`
- Then `systemctl --user restart pipewire`.
- Check with `bash scripts/mic-filter.sh status`.

## Open items

- Roommate rejection cannot be measured without a consenting roommate.
- Overlapping speech (owner and roommate at the same time) will not be separated by the verifier.
- The watchdog and CPU-cap unit (`CPUQuota`, `CPUWeight`, E-core pinning) are not written yet.

## Offline capture and scoring helper

`scripts/clean-voice-offline.py` is independent of `mic-filter.sh enroll` and does not change the live
filter or restart any service. Use it only for the owner's voice. Capture requires an explicit physical
`alsa_input.*` source; inspect `pw-dump` to find its node name. It creates a private
`~/.local/state/clean-voice-mic/offline-enrollment/` directory (0700) and refuses to overwrite takes.

For each split (`enroll`, then a **separate** `heldout` take), record each combination of profile
(`normal`, `whisper`) and facing (`laptop`, `away`). Use the same speech content and setup for each:

```bash
python3 scripts/clean-voice-offline.py capture --source 'alsa_input.REPLACE_WITH_PHYSICAL_NODE' \
  --split enroll --profile normal --facing laptop --take 1 --seconds 60
# Repeat for normal/away, whisper/laptop, whisper/away and all four with --split heldout.
```

The scoring interpreter needs local installations of NumPy, PyTorch, SpeechBrain and `silero-vad`, plus
an already downloaded local `speechbrain/spkrec-ecapa-voxceleb` model directory. Nothing is downloaded by
this workflow. Run it with that environment's Python:

```bash
python3 scripts/clean-voice-offline.py score --model /path/to/local/ecapa-model --name session1
```

The report and embeddings are private JSON in the same directory. It computes VAD-selected 1.5 s windows
at 0.5 s hops, normalizes their RMS to −26 dBFS, and derives separate normalized mean and spread profiles.
It uses the held-out windows to **calibrate** a fifth-percentile threshold for each profile and shows
per-condition scores and acceptance. Those same windows are used for calibration, so this is not an
independent estimate of the final false-reject rate; collect a further separate test before any rollout.
No roommate false-accept rate, whisper-specific threshold ordering, offline gate audio, live CPU behavior,
or ≥95% gate result is established by this report. Roommate recordings require explicit consent.
