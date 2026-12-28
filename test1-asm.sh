#!/usr/bin/env bash
set -euo pipefail
POST="${POST:-bmi2}"; OS="${OS:-W}"
FASMG="./fasmg.exe"          # same assembler for BOTH builds — never one from PATH

BR="$(git rev-parse --abbrev-ref HEAD)"
echo "branch: $BR"
[ "$BR" = "nnue-sf19" ] || { echo "run: git checkout nnue-sf19"; exit 1; }
ls x86/NNUE_*.asm >/dev/null || { echo "NNUE files missing on this branch"; exit 1; }

BASE=../asmfish-base
[ -d "$BASE" ] || git worktree add --detach "$BASE" master
[ -x "$BASE/fasmg.exe" ] || cp "$FASMG" "$BASE/fasmg.exe"

echo "== baseline (master, detached) =="
( cd "$BASE"
  ./fasmg.exe x86/fish.asm base.exe -e 100 -i "VERSION_OS='$OS'" -i "VERSION_POST='$POST'"
  printf 'bench\nquit\n' | ./base.exe | tail -4 )

echo "== patched ($BR) =="
"$FASMG" x86/fish.asm asmfish.exe -e 100 -i "VERSION_OS='$OS'" -i "VERSION_POST='$POST'"
printf 'bench\nquit\n' | ./asmfish.exe | tail -4