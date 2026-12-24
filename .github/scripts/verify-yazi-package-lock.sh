#!/usr/bin/env bash
#
# Checks that the Yazi package lock actually installs: `ya pkg install` fetches
# every plugin/flavor at its pinned rev and fails when a hash does not match, then
# each installed package is checked for the entry file Yazi loads.
#
# Run from the repo root with `ya` on PATH. Exit status is the verdict.

set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
package_file="${repo_root}/home/dot_config/yazi/package.toml.tmpl"

if ! command -v ya >/dev/null 2>&1; then
  echo "ya is required to verify the Yazi package lock" >&2
  exit 1
fi

tmp_dir="$(mktemp -d)"
trap 'chmod -R +w "${tmp_dir}" 2>/dev/null || true; rm -rf "${tmp_dir}"' EXIT

mkdir -p "${tmp_dir}/config/yazi" "${tmp_dir}/home" "${tmp_dir}/cache" "${tmp_dir}/data"
cp "${package_file}" "${tmp_dir}/config/yazi/package.toml"

export HOME="${tmp_dir}/home" XDG_CACHE_HOME="${tmp_dir}/cache" \
  XDG_CONFIG_HOME="${tmp_dir}/config" XDG_DATA_HOME="${tmp_dir}/data"

ya pkg install

# Yazi's Windows/other configs resolve the config dir differently; derive it.
config_dir="${XDG_CONFIG_HOME}/yazi"
failed=0
checked=0

for dir in "${config_dir}"/plugins/*.yazi; do
  [[ -d "${dir}" ]] || continue
  checked=$((checked + 1))
  if [[ ! -s "${dir}/main.lua" ]]; then
    echo "FAIL: ${dir##*/} has no non-empty main.lua" >&2
    failed=1
  fi
done

for dir in "${config_dir}"/flavors/*.yazi; do
  [[ -d "${dir}" ]] || continue
  checked=$((checked + 1))
  if [[ ! -s "${dir}/flavor.toml" ]]; then
    echo "FAIL: ${dir##*/} has no non-empty flavor.toml" >&2
    failed=1
  fi
done

expected="$(grep -c '^use = ' "${package_file}" || true)"
if [[ "${checked}" -ne "${expected}" ]]; then
  echo "FAIL: ${expected} packages locked, ${checked} installed" >&2
  failed=1
fi

if [[ "${failed}" -ne 0 ]]; then
  exit 1
fi
echo "Yazi package lock verified: ${checked} packages installed and loadable."
