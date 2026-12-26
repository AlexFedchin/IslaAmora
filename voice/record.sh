#!/usr/bin/env bash
# Record what is missing (GPU, about 7 GB). Can be stopped and started again. tools/triton: a triton-windows wheel, unpacked; it makes it twice as fast.
cd "$(dirname "$0")/.."
R=$(pwd -W 2>/dev/null || pwd)
export CC="$R/tools/triton/triton/runtime/tcc/tcc.exe" PYTHONPATH="$R/tools/triton"
C:/Users/1/venvs/voxcpm/Scripts/python.exe voice/bake_vo.py record "${@:-1}" > logs/record.log 2>&1
