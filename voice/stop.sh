#!/usr/bin/env bash
# Stop voice/record.sh; it goes on where it was next time.
powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='python.exe'\" | Where-Object { \$_.CommandLine -like '*voice/bake_vo.py record*' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force }"
