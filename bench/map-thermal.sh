#!/bin/sh
set -eu
mkdir -p build
top=${1:-thermal_socket}
rtl=${2:-bench/thermal_socket.v}
yosys -Q -q -p "read_verilog $rtl; hierarchy -check -top $top; proc; select -assert-none t:\$dlatch t:\$adlatch; synth_ice40 -top $top -json build/thermal.json"
cat > build/clocks.py <<'CLOCKS'
ctx.addClock("clk", 64)
ctx.addClock("reference_clk", 32)
CLOCKS
nextpnr-ice40 --hx8k --package ct256 --seed 121102 --json build/thermal.json --pcf bench/thermal.pcf --pre-pack build/clocks.py --asc build/thermal.asc --report build/thermal-report.json >build/thermal.log 2>&1 || { cat build/thermal.log; exit 1; }
grep -E 'ICESTORM_RAM:|SB_IO:|Max frequency' build/thermal.log
test -s build/thermal.asc
