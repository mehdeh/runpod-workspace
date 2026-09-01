#!/usr/bin/env bash
# GPU-only check (fails on CPU pods). Prefer check-pod.sh for mixed CPU/GPU workflow.
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/check-pod.sh" --require-gpu "$@"
