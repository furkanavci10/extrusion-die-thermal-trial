#!/bin/sh
set -eu
mkdir -p build
cmake -S . -B build/host >/dev/null
cmake --build build/host >/dev/null
build/host/command_wire data/permit-commands.trace build/permit-cmd.mem 7
iverilog -g2005 -s permit_trace_tb -o build/permit bench/bridge_probe.v bench/permit_trace_tb.v
vvp build/permit +permit="${1:-1}"
