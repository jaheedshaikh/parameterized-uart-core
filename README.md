<div align="center">

# Parameterized UART Core

**A configurable UART transmitter and receiver in Verilog, with run-time baud rate selection**

![Language](https://img.shields.io/badge/language-Verilog-blue)
![Board](https://img.shields.io/badge/board-PYNQ--Z2-orange)
![Testbenches](https://img.shields.io/badge/testbenches-5%20passing-brightgreen)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

[Overview](#overview) • [Block diagram](#block-diagram) • [Working](#working) • [Applications](#applications) • [Results](#results) • [Run](#getting-started)

</div>

## Overview
UART (Universal Asynchronous Receiver/Transmitter) sends data one bit at a time over a single wire in each direction, without a shared clock. This Verilog core has a configurable frame format, a baud rate that can be changed at run time, and error detection.

| Feature | Details |
|---|---|
| Data / parity / stop | 5 to 8 bits / none, even, odd / 1 or 2 |
| Baud rate | 9600 to 921600 presets, or a custom divisor |
| Receiver | 16x oversampling, synchronizer, glitch rejection |
| Error flags | Parity, framing, overrun |

## Block diagram
```mermaid
flowchart LR
    subgraph CORE[uart_top]
        LUT[Baud divisor table] --> MUX{Divisor select}
        MUX --> BG[Baud generator]
        BG -->|16x tick| TX[Transmitter]
        BG -->|16x tick| RX[Receiver]
        PG[Parity generator] --- TX
        PC[Parity checker] --- RX
    end
    SEL[baud_sel] --> LUT
    OVR[div_override] --> MUX
    IN[tx_data, tx_start] --> TX
    TX --> TXD([txd])
    TX --> ST[tx_busy, tx_done]
    RXD([rxd]) --> RX
    RX --> OUT[rx_data, rx_valid]
    RX --> ERR[error flags]
```

## Working
### Frame format
The line stays high when idle. A frame is sent least significant bit first.

```mermaid
flowchart LR
    I[Idle: 1] --> S[Start: 0] --> D[Data: 5 to 8 bits] --> P[Parity: optional] --> T[Stop: 1 or 2 bits]
```

1. **Baud generation:** a counter produces a tick at 16 times the baud rate, using `divisor = round(clock / (baud × 16))`.
2. **Transmission:** a pulse on `tx_start` loads `tx_data`. The transmitter sends the start, data, parity and stop bits, each lasting 16 ticks.
3. **Reception:** the receiver detects the line going low, confirms the start bit at its middle, then samples each following bit at mid-bit.
4. **Error checking:** wrong parity, a low stop bit or an unread previous byte raises the matching error flag.

## Applications
- Serial communication between an FPGA and a PC, for example a debug console or data logging
- Links to microcontrollers, GPS, Bluetooth and GSM modules
- Sending commands to and reading status from embedded systems
- A reusable peripheral block in larger FPGA or SoC designs
- Learning state machines, oversampling and testbench design

## Results
### Design
<p align="center"><img src="docs/images/rtl_schematic.png" alt="RTL schematic of the board-level design" width="100%"><br><em>Figure 1: RTL schematic of the board-level design</em></p>

### Simulation
<p align="center"><img src="docs/images/sim_baud.png" alt="Baud rate generator (baud_tb)" width="100%"><br><em>Figure 2: Baud rate generator (baud_tb)</em></p>

<p align="center"><img src="docs/images/sim_tx.png" alt="Transmitter (tx_tb)" width="100%"><br><em>Figure 3: Transmitter (tx_tb)</em></p>

<p align="center"><img src="docs/images/sim_rx.png" alt="Receiver (rx_tb)" width="100%"><br><em>Figure 4: Receiver (rx_tb)</em></p>

<p align="center"><img src="docs/images/uart_top_waveform.png" alt="Top-level loopback (uart_top_tb)" width="100%"><br><em>Figure 5: Top-level loopback (uart_top_tb)</em></p>

<p align="center"><img src="docs/images/sim_echo.png" alt="Echo test (echo_tb)" width="100%"><br><em>Figure 6: Echo test (echo_tb)</em></p>

<p align="center"><img src="docs/images/sim_errors.png" alt="Error detection and recovery" width="100%"><br><em>Figure 7: Error detection and recovery</em></p>

### Timing and power
Setup slack is 5.085 ns and hold slack 0.132 ns, with all constraints met.

<p align="center"><img src="docs/images/timing_summary.png" alt="Vivado timing summary" width="100%"><br><em>Figure 8: Vivado timing summary</em></p>

Estimated on-chip power is 0.217 W, mostly from the clock manager (MMCM) and device static power. Vivado estimated this from the synthesized netlist with low confidence.

<p align="center"><img src="docs/images/power_summary.png" alt="Vivado power estimate" width="100%"><br><em>Figure 9: Vivado power estimate</em></p>

## Getting started
**Simulate** with Icarus Verilog:

    sh scripts/run_all.sh

**Build** in the Vivado Tcl console:

    source scripts/create_project.tcl
    source scripts/build_bitstream.tcl

Check the pins in `constraints/pynq_z2_uart.xdc` before building.

**Note:** 460800 and 921600 baud have about 3% error with a 100 MHz clock. Change the baud rate only while the link is idle.

## Project structure
```text
Parameterized_UART_Core/
├── rtl/                        Design sources
│   ├── uart_top.v              Core: baud generator + TX + RX
│   ├── uart_tx.v               Transmitter
│   ├── uart_rx.v               Receiver
│   ├── baud_generator.v        16x tick generator
│   ├── baud_divisor_lut.v      Baud preset table
│   ├── parity_generator.v      Parity for transmit
│   ├── parity_checker.v        Parity check for receive
│   ├── uart_echo.v             Echo / self-test application
│   ├── uart_board_top.v        PYNQ-Z2 wrapper
│   └── uart_config.vh          Default settings
├── sim/                        Testbenches
│   ├── baud_tb.v
│   ├── tx_tb.v
│   ├── rx_tb.v
│   ├── uart_top_tb.v
│   └── echo_tb.v
├── constraints/
│   └── pynq_z2_uart.xdc        Pins and timing
├── scripts/
│   ├── create_project.tcl      Create the Vivado project
│   ├── build_bitstream.tcl     Synthesis to bitstream
│   └── run_all.sh              Run all tests (Icarus Verilog)
├── docs/
│   ├── specification.md
│   ├── verification_results.md
│   ├── hardware_test.md
│   └── images/
├── reports/                    Vivado report output
├── LICENSE
└── README.md
```

## Status
Verified in simulation. Hardware testing on the board has not been recorded yet (see `docs/hardware_test.md`).

## License
MIT, see [LICENSE](LICENSE).
