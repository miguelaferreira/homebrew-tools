#!/usr/bin/env bash
#
# Run the same checks CI does against the devex formulas on this machine:
# brew style, brew audit --strict, install, brew test and uninstall.
#
#   scripts/test-formulas.sh [--offline] [--no-lint] [formula...]
#
# Defaults to devex-cli and devex-cli-jdk. --offline skips `brew audit --online`;
# --no-lint skips style and audit (install and test only).
# The formulas conflict with each other (both ship `devex`), so they are installed
# one at a time and removed again; the script refuses to run if either is installed.

set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

online=(--online)
lint=1
formulas=()
for arg in "$@"; do
  case "${arg}" in
    --offline) online=() ;;
    --no-lint) lint=0 ;;
    -h|--help) sed -n '3,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) die "unknown option ${arg}" ;;
    *) formulas+=("${arg}") ;;
  esac
done
[[ ${#formulas[@]} -gt 0 ]] || formulas=(devex-cli devex-cli-jdk)

command -v brew >/dev/null 2>&1 || die "Homebrew is not installed"

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

# Find the tap that points at this checkout (CI symlinks the workspace into Taps).
tap=""
while read -r candidate; do
  dir="$(brew --repository "${candidate}" 2>/dev/null || true)"
  if [[ -d "${dir}" && "$(cd "${dir}" && pwd -P)" == "${root}" ]]; then
    tap="${candidate}"
    break
  fi
done < <(brew tap)

if [[ -z "${tap}" ]]; then
  tap="miguelaferreira/tools"
  if brew tap | grep -qx "${tap}"; then
    echo "warning: tap ${tap} is not this checkout; testing the tapped copy at $(brew --repository "${tap}")" >&2
  else
    echo "==> brew tap ${tap} ${root}"
    brew tap "${tap}" "${root}"
  fi
fi

for f in devex-cli devex-cli-jdk; do
  if brew list --formula --versions "${f}" >/dev/null 2>&1; then
    die "${f} is installed; run 'brew uninstall ${f}' first"
  fi
done

failures=()
run() {
  echo "==> $*"
  "$@"
}

for formula in "${formulas[@]}"; do
  name="${tap}/${formula}"
  echo
  echo "##### ${name}"

  if [[ "${lint}" -eq 1 ]]; then
    if ! run brew style "${name}" || ! run brew audit --strict ${online[@]+"${online[@]}"} "${name}"; then
      failures+=("${formula}: style/audit")
      continue
    fi
  fi

  install_args=()
  # The JDK formula is a source build; never let a stray bottle hide a broken build.
  [[ "${formula}" == *-jdk ]] && install_args+=(--build-from-source)

  if [[ "${formula}" == "devex-cli" && "$(uname -s)" == "Darwin" && "$(uname -m)" != "arm64" ]]; then
    echo "skipping install of ${formula}: no native macOS Intel binary (use devex-cli-jdk)"
    continue
  fi

  if run brew install ${install_args[@]+"${install_args[@]}"} "${name}" && run brew test "${name}"; then
    run "$(brew --prefix)/bin/devex" -V
  else
    failures+=("${formula}: install/test")
  fi
  brew uninstall --force "${formula}" >/dev/null 2>&1 || true
done

echo
if [[ ${#failures[@]} -gt 0 ]]; then
  printf 'FAILED: %s\n' "${failures[@]}" >&2
  exit 1
fi
echo "All checks passed."
