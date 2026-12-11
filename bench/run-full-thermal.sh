#!/bin/sh
set -eu
mkdir -p build
iverilog -g2005 -s thermal_window_tb -o build/thermal bench/thermal_window_tb.v
vvp build/thermal +thermal="${1:-1}"
