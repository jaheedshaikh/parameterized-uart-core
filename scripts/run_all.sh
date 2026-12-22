#!/bin/sh
# Regression with Icarus Verilog (optional, Linux / macOS / Git-Bash).
# Run from the project root:  sh scripts/run_all.sh
cd "$(dirname "$0")/../rtl" || exit 1
RTL="baud_generator.v baud_divisor_lut.v parity_generator.v parity_checker.v uart_tx.v uart_rx.v uart_top.v uart_echo.v"
fail=0
for tb in baud_tb tx_tb rx_tb uart_top_tb echo_tb; do
    iverilog -g2005 -I. -o /tmp/$tb.vvp $RTL ../sim/$tb.v || { echo "$tb: COMPILE ERROR"; fail=1; continue; }
    out=$(vvp /tmp/$tb.vvp)
    echo "$out" | grep -E "PASS|FAIL|TIMEOUT|rx_tol"
    echo "$out" | grep -q "$tb: PASS" || fail=1
done
[ $fail -eq 0 ] && echo "ALL TESTBENCHES PASS" || echo "SOME TESTBENCHES FAILED"
exit $fail
