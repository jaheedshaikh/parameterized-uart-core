# Phases 4 to 6: Receiver, Integration and Verification Results (with run-time baud rate) (Icarus Verilog)

## Receiver design (uart_rx, parity_checker)
- 2-FF synchronizer on rxd
- Start detected on a tick while the line is low and "armed" (line seen high since the last frame)
- Start bit re-checked 8 ticks later (mid-bit); a glitch shorter than half a bit is rejected
- Data, parity and stop bits sampled every 16 ticks (mid-bit); data stored right-aligned (LSB first)
- rx_valid, parity_err, frame_err are one-clock pulses at mid last stop bit
- overrun_err: a byte finished while the previous byte was not acknowledged with rx_read; the new byte is dropped, the old one is kept
- Re-arm rule: after a framing error or break the receiver waits for the line to go high before looking for a new start bit

## rx_tb (6 frame formats: 8N1 8E1 8O1 8N2 7E2 5O1)
| Test | Result |
|---|---|
| 8 good data patterns per format | PASS |
| Parity error injection (formats with parity) | parity_err = 1, data still delivered: PASS |
| Framing error (stop bit = 0) and recovery frame | frame_err = 1, next frame OK: PASS |
| Break condition (line low for 25 bit times) | exactly one frame, no re-trigger: PASS |
| Start-bit glitch (20 clocks low) | ignored, no frame: PASS |
| Overrun (second byte before rx_read) | second byte dropped, overrun_err once, first byte intact: PASS |

## Baud-mismatch tolerance (rx_tol, 8N1, 16x oversampling, 6 test bytes)
| Transmitter vs receiver | Result |
|---|---|
| Transmitter slower | received correctly up to +5.21 % (bit time 101 vs 96 clocks) |
| Transmitter faster | received correctly up to -4.17 % (bit time 92 vs 96 clocks) |
| Requirement | at least +-2 % (the testbench fails below this) |

The receiver tolerates roughly twice the commonly required +-2 %. Combined with the +0.47 % baud error of the
100 MHz / 115200 divisor, a mismatch of this size against a standard device is well inside the limits.

## uart_top_tb (loopback txd -> rxd, scoreboard)
- Six frame formats (8N1 8E1 8O1 8N2 7E2 5O1) with div_override = 6 (1 Mbaud), 24 back-to-back bytes each
- 8N1 with baud_sel = 4 (115200)
- Run-time baud programming: the same core is switched through baud_sel 0..7 and then div_override = 100 while idle;
  every byte loops back intact, and the real start-bit width on txd is measured:

| baud_sel | Baud | div_val | Measured bit time (clocks) | = 16 x div |
|---|---|---|---|---|
| 7 | 921600 | 7 | 112 | yes |
| 6 | 460800 | 14 | 224 | yes |
| 5 | 230400 | 27 | 432 | yes |
| 4 | 115200 | 54 | 864 (8.64 us) | yes |
| 3 | 57600 | 109 | 1744 | yes |
| 2 | 38400 | 163 | 2608 | yes |
| 1 | 19200 | 326 | 5216 | yes |
| 0 | 9600 | 651 | 10416 | yes |
| override | 62500 | 100 | 1600 | yes |

Result: PASS (zero parity / framing / overrun errors, tx_done count correct)

## echo_tb (hardware-test application uart_echo)
- ECHO: 16 back-to-back bytes returned unchanged and in order; a framing error sets err_sticky
- SELFTEST: internal loopback sends 0,1,2,... and err_sticky stays 0
Result: PASS

## Fault-injection (mutation) testing
Each fault below was inserted into the RTL on purpose; the matching testbench reported FAIL every time.

| Block | Fault inserted | Detected by |
|---|---|---|
| baud_generator | divisor off by one | baud_tb |
| uart_tx | parity bit inverted | tx_tb |
| uart_rx | start check too early (glitch accepted) | rx_tb |
| uart_rx | framing error never reported | rx_tb |
| uart_rx | parity error never reported | rx_tb |
| uart_rx | overrun detection removed | rx_tb |
| uart_rx | no re-arm after framing error / break | rx_tb (needed the break test, added after the first run missed it) |
| uart_rx | data bits inverted | rx_tb |
| parity_checker | comparison inverted | uart_top_tb |
| uart_echo | wrong data echoed | echo_tb |
| uart_echo | framing error not flagged | echo_tb |
| uart_echo | self-test checker disabled | echo_tb |
| uart_top | div_override ignored | uart_top_tb |
| uart_top | baud_sel ignored | uart_top_tb |
| baud_divisor_lut | wrong divisor for one rate (230400, 9600) | uart_top_tb, baud_tb |
| baud_generator | smaller divisor not applied promptly | baud_tb |
| baud_generator | divisor off by one | uart_top_tb |

Run everything with: sh scripts/run_all.sh
