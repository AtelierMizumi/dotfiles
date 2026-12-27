#!/usr/bin/env bash
# install.sh in a home of its own, with stubs for everything that would reach the system or the network.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
W=$(mktemp -d)
trap 'rm -rf -- "$W"' EXIT

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

# A fresh home and stubs that write down how they were called.
setup() {
  T=$(mktemp -d -p "$W")
  mkdir -p "$T/home" "$T/bin"
  local p
  for p in sudo pacman niri sddm systemctl; do
    printf '#!/usr/bin/env bash\necho "%s $*" >>"%s/calls"\n' "$p" "$T" >"$T/bin/$p"
  done
  printf '#!/usr/bin/env bash\nexit 1\n' >"$T/bin/pgrep"
  # Links like stow does, file by file.
  cat >"$T/bin/stow" <<'S'
#!/usr/bin/env bash
while [[ "$1" == -* ]]; do case "$1" in -d) d=$2; shift 2 ;; -t) t=$2; shift 2 ;; *) shift ;; esac; done
for p in "$@"; do (cd "$d/$p" && find . -type f -printf '%P\n') | while read -r f; do mkdir -p "$t/$(dirname "$f")"; ln -sfn "$d/$p/$f" "$t/$f"; done; done
S
  chmod +x "$T/bin/"*
  : >"$T/calls"
}
go() { env -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME HOME="$T/home" PATH="$T/bin:$PATH" P3R_URL="$T/p3r-origin" DISPLAY_MANAGER_LINK="$T/display-manager.service" "$ROOT/install.sh" "$@" </dev/null 2>&1; }

t_needs_a_choice() {
  setup
  go >/dev/null && fail "no desktop named, but it went on"
  go plasma >/dev/null && fail "an unknown desktop was taken"
  [[ ! -s "$T/calls" ]] || fail "something was called"
}

t_mizu_on_a_fresh_home() {
  setup
  go mizu --yes >"$T/out" || fail "$(cat "$T/out")"
  grep -q 'sudo pacman -Syu --needed --noconfirm .*quickshell' "$T/calls" || fail "no packages"
  [[ "$(readlink -f "$T/home/.config/quickshell/mizu/shell.qml")" == "$ROOT/quickshell/.config/quickshell/mizu/shell.qml" ]] || fail "the shell is not linked"
  [[ "$(cat "$T/home/.config/niri/shell")" == mizu ]] || fail "Mizu is not the chosen shell"
  go mizu --yes >"$T/out" || fail "a second run fails: $(cat "$T/out")"
}

t_mizu_brings_a_login_screen_only_where_there_is_none() {
  setup
  go mizu --yes >"$T/out" || fail "$(cat "$T/out")"
  grep -qxF 'sudo systemctl enable sddm.service' "$T/calls" || fail "a machine without a login screen gets none"
  setup
  touch "$T/display-manager.service"
  go mizu --yes >"$T/out" || fail "$(cat "$T/out")"
  ! grep -q 'systemctl enable' "$T/calls" || fail "another login screen was replaced"
}

t_mizu_keeps_files_that_are_there() {
  setup
  mkdir -p "$T/home/.config/niri"
  echo mine >"$T/home/.config/niri/config.kdl"
  go mizu --yes >"$T/out" && fail "went over a file of the user"
  grep -q 'niri/config.kdl' "$T/out" || fail "does not name the file"
  [[ ! -s "$T/calls" ]] || fail "installed packages before it stopped"
  go mizu --yes --backup >"$T/out" || fail "$(cat "$T/out")"
  [[ "$(cat "$T"/home/.local/state/dotfiles/before-mizu-*/.config/niri/config.kdl)" == mine ]] || fail "the file is lost"
}

t_mizu_waits_for_plasma_to_stop() {
  setup
  printf '#!/usr/bin/env bash\nexit 0\n' >"$T/bin/pgrep"
  go mizu --yes >/dev/null && fail "installed while plasmashell runs"
  [[ ! -s "$T/calls" && ! -e "$T/home/.config" ]] || fail "something was changed"
}

t_dry_run_changes_nothing() {
  setup
  go mizu --dry-run >"$T/out" || fail "$(cat "$T/out")"
  go p3r --dry-run >>"$T/out" || fail "$(cat "$T/out")"
  grep -q 'git clone' "$T/out" || fail "does not say that it would get P3R"
  [[ ! -s "$T/calls" && -z "$(ls -A "$T/home")" ]] || fail "something was changed"
}

t_p3r_is_fetched_once_and_gets_the_options() {
  setup
  mkdir -p "$T/p3r-origin/scripts"
  printf '#!/usr/bin/env bash\nprintf "setup %%s\\n" "$*" >>"%s/calls"\n' "$T" >"$T/p3r-origin/scripts/setup.sh"
  chmod +x "$T/p3r-origin/scripts/setup.sh"
  (cd "$T/p3r-origin" && git init -q && git add . && git -c user.name=t -c user.email=t@example.org commit -qm x) || fail "no test repository"
  touch "$T/a.tar.gz"
  (cd "$T" && go p3r --yes --assets a.tar.gz) >"$T/out" || fail "$(cat "$T/out")"
  grep -qxF "setup --yes --assets $T/a.tar.gz" "$T/calls" || fail "called with: $(cat "$T/calls")"
  go p3r --update >"$T/out" || fail "$(cat "$T/out")"
  grep -qxF "setup --update" "$T/calls" || fail "no update"
}

passed=0
failed=0
for name in $(compgen -A function | grep '^t_' | sort); do
  if ("$name"); then
    echo "PASS ${name#t_}"
    passed=$((passed + 1))
  else
    echo "FAIL ${name#t_}"
    failed=$((failed + 1))
  fi
done
echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
