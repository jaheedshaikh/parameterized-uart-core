# Parameterized UART Core

A UART transmitter and receiver written in Verilog, with a configurable frame format and a baud rate that can be changed at run time. Targets the PYNQ-Z2 board (xc7z020clg400-1).

## Features
- 5 to 8 data bits, none/even/odd parity, 1 or 2 stop bits (set by parameters)
- 8 standard baud rates (9600 to 921600) or a custom 16-bit divisor
- 16x oversampling receiver with input synchronizer and start-bit glitch rejection
- Parity, framing and overrun error flags
- Echo and self-test application for board testing
- Five self-checking testbenches

## Project structure
| Folder | Contents |
|---|---|
| `rtl/` | Design sources (`uart_top.v` is the core, `uart_board_top.v` is the board wrapper) |
| `sim/` | Testbenches |
| `constraints/` | PYNQ-Z2 pin and timing constraints |
| `scripts/` | Vivado and Icarus Verilog scripts |
| `docs/` | Specification, verification results, hardware test procedure |

## Run the simulations
With Icarus Verilog:

    sh scripts/run_all.sh

All five testbenches (`baud_tb`, `tx_tb`, `rx_tb`, `uart_top_tb`, `echo_tb`) should print PASS.

## Build with Vivado
In the Tcl console, from the project folder:

    source scripts/create_project.tcl
    source scripts/build_bitstream.tcl

Check the pins in `constraints/pynq_z2_uart.xdc` against the official PYNQ-Z2 master XDC first.

## Baud rate
| `baud_sel` | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| Baud | 9600 | 19200 | 38400 | 57600 | 115200 | 230400 | 460800 | 921600 |
| Error at 100 MHz | +0.01% | -0.15% | -0.15% | -0.45% | +0.47% | +0.47% | -3.12% | -3.12% |

Change the baud rate only while the link is idle.

## Results
![Top-level simulation](docs/images/uart_top_waveform.png)

Vivado timing summary: all constraints met, setup slack 5.085 ns, hold slack 0.132 ns.

![Timing summary](docs/images/timing_summary.png)

## Status
Verified in simulation. Hardware testing on the board has not been recorded yet (see `docs/hardware_test.md`).

## License
MIT, see [LICENSE](LICENSE).
