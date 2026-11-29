# Dotfiles CI Recovery & Live2D Verification Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the full dotfiles suite pass from a clean checkout with declared inputs, then reconcile the GPU PR and verify the already-merged Live2D fixes before release.

**Architecture:** Dotfiles owns its workflow, deterministic fixtures and test configuration; the suite consumes an explicitly located, commit-pinned `mizu-l2d` checkout without installing its daemon. The portable suite tests palette rendering; the Arch installation gate independently verifies the real ColdRipple file. GPU reconciliation and Live2D runtime smoke are separate verification phases, not part of the CI bugfix.

**Tech Stack:** GitHub Actions, Bash, Python `unittest` + Pillow, Niri, Noctalia, Node `node:test` and the existing Live2D desktop harness.

**Spec:** Agreed triage in chat: separate CI from existing WIP; replace machine-specific test inputs with reproducible equivalents while preserving coverage; keep the real wallpaper install check; consolidate duplicate GPU work; verify Live2D issues #1/#2 before release without reopening them absent a repro.

## Global constraints

- Start the fix from `origin/feat/mizu-l2d` (`14b8cf7e3b3c1badc1401d84f2101e6ce40247e7` at planning time); recheck both remotes and re-evaluate the baseline if either head moves. Check the `main` workflow separately, since it did not have this workflow at planning time. Do not edit `main` as part of this fix.
- Work in a separate, approved worktree; leave the current working tree, including untracked files, alone. Do not stow from a worktree or change live Plasma/Niri configuration. No host package changes or privileged commands during the CI pass.
- Test-first for behavior changes: record the original failure, add a regression where appropriate, observe RED, then GREEN. Do not remove, weaken or skip assertions to get CI green. Do not commit, push, merge, close a PR, or publish a release without authorization.
- Keep read-only CI permissions. Cross-repo checkout uses a full SHA, public read access and no persisted credentials; do not introduce a PAT. Keep workflow dependencies out of the desktop package manifest.
- No runtime refactor or rewrite of Mizu's daemon. No changes to Noctalia's Plasma-protection settings or to the installed wallpaper default.

## Review focus

- **Task 1:** Can the Live2D assertions run from an explicit path unrelated to the developer's home, including a path containing spaces? Does a missing dependency fail once with an actionable error rather than cascading through imports?
- **Task 2:** Can rendering pass without ColdRipple on disk, while an invalid include still fails and a missing installed wallpaper still fails the separate host gate?
- **Task 3:** Do the same commands pass on a provisioned clean runner with the intended tooling actually exercised, not silently skipped?
- **Task 4:** Does test teardown remove only its own fixture processes and leave the other runtime's process alive until teardown?
- **Tasks 5–6:** Is there only one GPU implementation, and does the actual Live2D runtime still distinguish hotspots and voice behavior already fixed on `master`?

## Baseline evidence

- [PR #1 CI log](https://github.com/AtelierMizumi/dotfiles/actions/runs/44094114940/job/134076605323): Governance checks pass; test suite reports **300 pass / 17 fail / 11 skip**. Failure classes include hardcoded `mizu-l2d` paths, missing `PIL`, and missing ColdRipple. That run used an older PR merge SHA; it is evidence of failure types, not a verdict on the current working tree.
- Current dotfiles WIP: **398 pass / 2 fail / 0 skip**, both failures tied to ColdRipple. `test_keep_awake_state.sh` reports success while printing cleanup errors.
- `mizu-l2d:master` at `b7712458764ad001283009a34a1a5d247eff9502`: **61 Node tests pass**. Fixes for [voice #1](https://github.com/AtelierMizumi/mizu-l2d/issues/1) and [tips-off hotspot #2](https://github.com/AtelierMizumi/mizu-l2d/issues/2) are after the `v0.2.0-beta` tag.

## Task 0 — Isolate and capture baseline

**Files:** No code changes. **Interfaces:** Pinned dotfiles base; writable isolated worktree; scratch checkout of the companion repository when needed.

- [ ] Recheck `git status --short --branch`, `git worktree list`, and the remote SHA. With worktree approval, create `fix/dotfiles-ci` from `origin/feat/mizu-l2d` in an ignored location. Never stash or switch the current dirty checkout for this task.
- [ ] Capture `bash tests/run-all.sh` plus the exact tool versions and paths. Record failures before editing. When comparing to PR #1, record both the tested SHA and whether `niri`/`noctalia` ran.

## Task 1 — Resolve the companion repo explicitly

**Files:** Modify `tests/test_l2d_cache.py`, `tests/test_mizu_l2d.py`; create `tests/l2d_test_support.py` and its regression tests. **Interfaces:** `MIZU_L2D_REPO` accepts an explicit source-checkout directory; unset defaults to a checkout named `mizu-l2d` beside the `dotfiles` repo. `resolve_l2d_repo()` returns an absolute `Path` and names the missing directory/file and `MIZU_L2D_REPO` on failure.

- [ ] RED: reproduce cache/integration failures on a clean checkout without the developer's hardcoded path. Add resolver tests for explicit override (including spaces), default sibling and missing dependency. Preserve all cache/daemon assertions.
- [ ] GREEN: replace every hardcoded root in the two files with the shared resolver. Resolve lazily for the external-repo tests so unrelated local assertions remain runnable. Account for `python3 -I`: make imports work under the existing unittest discovery mode, without global `PYTHONPATH`.
- [ ] Run `MIZU_L2D_REPO="$companion" python3 -IB -m unittest discover -s tests -p 'test_l2d_cache.py' -v` and repeat with `test_mizu_l2d.py`. Repeat with a nonexistent root and verify the explicit diagnostic. Check `git grep` for remaining hardcoded home paths in these tests.

## Task 2 — Separate rendering fixtures from the Arch install check

**Files:** Modify `tests/test_noctalia_config.py` and `README.md`; create `scripts/check-noctalia-wallpaper.sh` and `tests/test_noctalia_wallpaper.sh`. **Interfaces:** `scripts/check-noctalia-wallpaper.sh [config.toml]` reads the configured default and fails with the missing path if it is not a readable regular file; the default argument is the repo Noctalia config. Portable tests continue to assert the exact configured ColdRipple path.

- [ ] RED: run `python3 -IB -m unittest discover -s tests -p 'test_noctalia_config.py' -v` on a machine without ColdRipple. Add a host-gate regression using a temp config: passing with a readable fixture, failing with a missing target and naming that target, failing on malformed config. Verify the new regression distinguishes missing file from missing config.
- [ ] GREEN: generate a small deterministic RGB image with Pillow for the render test, then run real `noctalia theme` and `niri validate`. Keep checks for unresolved tokens and color syntax; use a required include in the isolated rendered-file test so it cannot pass without reading the generated KDL. Keep the static default-path assertion. Place the existing installed-file requirement in the new Arch install gate and wire that gate into README's install runbook before first login.
- [ ] Run the focused Noctalia suite and `bash tests/test_noctalia_wallpaper.sh` without ColdRipple present. Confirm the portable suite succeeds with both tools available and the standalone host gate still fails on the real missing path. Do not install wallpaper or change the runtime path just to make the portable tests pass.

## Task 3 — Provision and prove the actual CI job

**Files:** Modify `.github/workflows/governance.yml` and `docs/governance-ci.md`; add a repository test dependency manifest only if needed by the selected runner. **Interfaces:** CI hands the resolved companion checkout path to the existing `bash tests/run-all.sh` command; the installed interpreter that owns Pillow must be the one invoked by the runner.

- [ ] RED: correlate the current branch baseline with PR #1's failure log; show missing tools/inputs on an unprovisioned runner. Confirm public access and availability of the companion commit before choosing checkout wiring.
- [ ] GREEN: use a pinned Arch Linux container or an equivalent verified runner image that can run both real `niri validate` and `noctalia theme`. Stock Ubuntu availability alone is not sufficient. In an Arch job install dependencies from trusted repos with a consistent full upgrade, including `niri`, `noctalia`, `python-pillow`, `systemd`, `imagemagick`, `nodejs`, `jq`, `shellcheck`, Python and Git; enumerate any additional inputs from the test runner. Verify the actual Python can import `PIL`, and print required tool versions up front. Do not install Plasma or start a compositor in CI. Run the container as a CI-only environment, not on the user's host.
- [ ] Check out `AtelierMizumi/mizu-l2d` at `b7712458764ad001283009a34a1a5d247eff9502` into a dedicated directory within `GITHUB_WORKSPACE`; export its absolute path as `MIZU_L2D_REPO` for the test step. Preserve the current Governance checks and their fixture harness. Document local invocation and companion-pin update procedure.
- [ ] Run `bash scripts/governance-check.sh`, `bash scripts/test-governance-check.sh`, and `bash tests/run-all.sh` in the provisioned environment without the developer's installed files. Report pass/fail/skip counts and explain any existing skip; the Niri/Noctalia render checks and companion assertions must execute. After authorized submission, verify the hosted check against the exact PR SHA; local green alone does not certify hosted CI.

## Task 4 — Fix Keep Awake fixture teardown

**Files:** `tests/test_keep_awake_state.sh`; leave production `keep-awake-state.sh` and `QuickSource.qml` unchanged unless a separately reproduced runtime defect warrants a different task. **Interfaces:** test cases retain their assertions and own cleanup for temporary dirs and fixture processes.

- [ ] RED: `bash tests/test_keep_awake_state.sh` currently prints `tmp: unbound variable` and `other: unbound variable` despite exit 0. Add a regression harness or assertion that catches cleanup errors and orphaned fixture processes, including an assertion failure after fixture setup.
- [ ] GREEN: make cleanup run while fixture values are valid (for example, give each fixture case its own subshell and capture owned resource identifiers); preserve the assertion that restoring one runtime dir leaves the other inhibitor untouched until cleanup. Never kill by a global name or target the live session.
- [ ] Verify focused suite with no cleanup warnings and no remaining fixture children, then rerun the full suite. This is independently reviewable from dependency provisioning.

## Task 5 — Reconcile GPU PR after CI is green

**Files:** Review `niri/.config/niri/config.kdl`, `scripts/niri-render-gpu`, `docs/niri-render-gpu.md`, `tests/test_niri_render_gpu.sh`. **Interfaces:** One optional `gpu.kdl` include, one CLI and rollback contract.

- [ ] Compare [PR #1](https://github.com/AtelierMizumi/dotfiles/pull/1) with local GPU WIP in read-only diffs. Keep the implementation that covers vendor selection, isolated config paths and rollback on validation failure; integrate only the GPU-specific paths/hunks. Do not mix in layout, Waydroid, network or palette work.
- [ ] Verify no override is needed to validate the base config, test valid writes under a scratch XDG config, and check validation failure preserves the previous config. Attach evidence to the chosen review path only after authorization. Recommend updating the existing PR if the branch can be updated without rewriting history; otherwise prepare a replacement and leave PR disposition to the maintainer. Actual Intel/NVIDIA relogin smoke is a separate manual check.

## Task 6 — Smoke-test Live2D fixes before release

**Files:** No product changes expected; follow `mizu-l2d/docs/superpowers/plans/2026-11-07-mizu-l2d-xfce-bot-harness-runbook.md`. **Interfaces:** Evidence is bound to the tested daemon SHA and written to scratch; no changes to the live niri session or current model cache.

- [ ] Run `node --test --test-reporter=tap tests/unit/*.test.mjs tests/unit/engine/*.test.mjs tests/xfce/*.test.mjs` in `mizu-l2d`; record counts. Run the isolated desktop harness with its runbook's guard and evidence steps, not on the user's Niri session. Missing runtime dependencies/models are blockers to report, not passes.
- [ ] For #2: compare the same zones with hints on/off using `gaoxiong_7`; also test the first click with hints already off on a fresh load. Save expected and observed actions per zone.
- [ ] For #1: on the approved Richelieu skin for `lisailiu_2`, record action and emitted dialogue/voice key across repeated and distinct interactions. Confirm unmapped actions do not all play the same generic line and supported actions still play the correct lines. Record a sound/log sample if available. Only reopen or create a regression issue if reproducible on the tested current SHA, and only with authorization.

## Execution order and exit gates

`0 → 1/2 → 3 → 5`; Task 4 is independently reviewable but must pass before final verification. Task 6 is a separate release-readiness check and can be run independently after its isolated runtime is ready. Run a cross-task review after integration. Keep unrelated working-tree files untouched; stop for approval before any write to GitHub. This document authorizes no implementation by itself.
