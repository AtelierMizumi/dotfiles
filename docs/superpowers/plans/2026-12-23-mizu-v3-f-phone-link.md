# Mizu v3, track F: The real phone - Spike Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Know which way of showing and touching the real OnePlus 13 inside the drawn one is good enough, and have it once in our hands.

**Architecture:** Two throwaway attempts on the same phone, measured the same way. The winner becomes `PhoneLinkService.qml` in a plan of its own.

**Tech Stack:** scrcpy 5.1, android-tools, niri window rules, perhaps v4l2loopback and QtMultimedia.

**Spec:** `docs/superpowers/specs/2026-12-23-mizu-v3-design.md` (read "The rules" and "Constraints" first)

**Needs from the owner:** `sudo pacman -S scrcpy android-tools`, the phone on a USB cable, USB debugging allowed. **Branch:** `spike/v3-phone-link`, in a worktree of its own.

## Global Constraints

- Everything stays in `spikes/phone-link/`; nothing is added to the shell. Local commits only.
- Always name the device by its serial. The Waydroid device (`192.168.240.112:5555`) is never a target.
- USB first. No ADB over the network until the owner asks: an open port 5555 lets anyone on that network in.
- No recording of the phone's screen; test pictures show the home screen or Settings only.
- Read the options from the installed `scrcpy --help`; the notes so far came from the 4.0 documents.

## Review Focus

- The cable is pulled out while mirroring: the drawn phone shows its own screen again, no frozen picture.
- The phone locks, or shows a banking or password screen: black is expected and explained.
- The keyboard must go to the phone while it is mirrored, and back to the desktop afterwards.

---

### Task 1: The measuring stick

- [ ] **Step 1:** `measure.sh`: a page on the phone shows a millisecond clock and flashes on touch; a camera or a side-by-side capture gives picture delay and touch-to-picture delay.
  Also CPU, memory and which GPU decodes. **Step 2:** A plain `scrcpy --serial <id>` window is the baseline.

### Task 2: Way 1, a window under a hole

- [ ] **Step 1:** scrcpy borderless, placed by a niri window rule at the drawn display's rectangle; the phone surface is transparent there and lets input through.
- [ ] **Step 2:** Answer: does the window stay below the phone's layer and above others; are the corners covered by the drawn bezel; does typing work while the
  phone's surface has exclusive keyboard focus; does it survive turning the phone in 3D (expected: hide while turned, show a still picture).

### Task 3: Way 2, video inside the shell

- [ ] **Step 1:** Only if Way 1 fails a question that matters. `scrcpy --v4l2-sink` into QtMultimedia, input through a second scrcpy without video, or its control socket.
  Needs a kernel module: the owner installs it. **Step 2:** The same measurements. The picture can then turn with the phone.

### Task 4: Apps beside the phone

- [ ] **Step 1:** `--new-display` with `--start-app` for two apps, each in its own floating window at 376 px beside the phone. Check: keyboard, copy and paste, closing one, what
  the phone itself shows meanwhile, and what happens to the app when its window closes.

### Task 5: Decide

- [ ] **Step 1:** One page with the table and a recommendation. Good enough means: touch to picture at most 80 ms over USB, typing and scrolling work, at most 10 % of a core.
  **Step 2:** Show the owner both on their own phone. Only then write the plan for `PhoneLinkService` and track A's Phone panel.
