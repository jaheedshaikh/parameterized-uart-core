# Parameterized UART Core: Phase 1 Specification

| Item | Value |
|---|---|
| Target board | PYNQ-Z2 (xc7z020clg400-1) |
| System clock | 100 MHz (from the 125 MHz board clock via clk_wiz_0) |
| Baud rate | Programmable at run time: baud_sel (9600 to 921600) or any 16-bit divisor (div_override); default 115200 |
| Data bits | 5 to 8 (default 8) |
| Parity | None / Even / Odd |
| Stop bits | 1 or 2 |
| RX oversampling | 16x, mid-bit sampling |
| Error flags | Parity, framing, overrun |
| Reset | Synchronous, active high |

## Baud divider

div_val = round(CLK_FREQ / (baud x 16)); for 115200 at 100 MHz: round(100e6 / 1,843,200) = round(54.25) = 54

- Actual baud = 100e6 / (54 x 16) = 115,740.7
- Error = +0.47 %

At 125 MHz directly: div 68, actual baud 114,889, error -0.27 %.

The baud generator takes the divisor as a run-time input. The divisor comes from `baud_divisor_lut` (selected by `baud_sel`)
or from `div_override`. A new value takes effect within one tick period. Change it only while the link is idle.

| baud_sel | Baud | div_val | Actual baud | Error |
|---|---|---|---|---|
| 0 | 9600 | 651 | 9601 | +0.01 % |
| 1 | 19200 | 326 | 19172 | -0.15 % |
| 2 | 38400 | 163 | 38344 | -0.15 % |
| 3 | 57600 | 109 | 57339 | -0.45 % |
| 4 | 115200 | 54 | 115741 | +0.47 % |
| 5 | 230400 | 27 | 231481 | +0.47 % |
| 6 | 460800 | 14 | 446429 | -3.12 % |
| 7 | 921600 | 7 | 892857 | -3.12 % |

460800 and 921600 baud have about 3 % error at 100 MHz with a 16x tick: usable against another device on the same
clock accuracy, but at the edge of the +-4 % tolerance measured for the receiver when talking to a device with its own error.

## Frame format

idle (1) | start (0) | D0..Dn-1 (LSB first) | [parity] | stop (1) x STOP_BITS

## Top-level interface

| Port | Dir | Width | Description |
|---|---|---|---|
| clk | in | 1 | 100 MHz system clock |
| rst | in | 1 | Active-high synchronous reset |
| baud_sel | in | 3 | Standard baud rate: 0=9600 1=19200 2=38400 3=57600 4=115200 5=230400 6=460800 7=921600 |
| div_override_en | in | 1 | 1 = use div_override instead of baud_sel |
| div_override | in | 16 | Custom divisor = round(clk / (baud x 16)); tick every div clocks |
| tx_start | in | 1 | Pulse to begin transmission |
| tx_data | in | 8 | Byte to send |
| tx_busy | out | 1 | High during transmission |
| tx_done | out | 1 | One-cycle pulse at end of frame |
| txd | out | 1 | Serial output (idle high) |
| rxd | in | 1 | Serial input |
| rx_read | in | 1 | Pulse when rx_data has been consumed (clears the overrun hold; may be tied to rx_valid) |
| rx_data | out | 8 | Received byte |
| rx_valid | out | 1 | One-cycle pulse when a byte is ready |
| parity_err | out | 1 | Parity mismatch (pulse, with rx_valid) |
| frame_err | out | 1 | Stop bit was not high (pulse, with rx_valid) |
| overrun_err | out | 1 | New byte finished before the previous one was read; the new byte is dropped (pulse) |

## Module list

baud_generator (programmable divisor), baud_divisor_lut, parity_generator, parity_checker, uart_tx, uart_rx, uart_top

Hardware-test additions (Phase 7/8): uart_echo (echo + self-test application), uart_board_top (PYNQ-Z2 wrapper with clk_wiz_0, reset synchronizer, SW1 baud select)
