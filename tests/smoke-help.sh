#!/usr/bin/env bash
# 遍历 scripts/ 下所有脚本执行 --help，要求退出码 0。见 docs/conventions.md 第 5.2 节。
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail=0
while IFS= read -r f; do
  case "$f" in
    *.py) cmd=(python3 "$f") ;;
    *)    cmd=("$f") ;;
  esac
  if ! "${cmd[@]}" --help >/dev/null 2>&1; then
    printf 'FAIL --help: %s\n' "${f#"$root"/}" >&2
    fail=1
  fi
done < <(find "$root/scripts" -type f \( -name '*.sh' -o -name '*.py' \) 2>/dev/null | sort)
if [ "$fail" -eq 0 ]; then
  echo "smoke: OK"
fi
exit "$fail"
