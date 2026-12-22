# Phase 8: PYNQ-Z2 Hardware Test Procedure

Status: procedure ready, NOT yet performed. Fill the result column after testing.

## Equipment
PYNQ-Z2 (USB powered), 3.3 V USB-serial adapter (do not use 5 V or RS-232 levels), jumper wires, PC terminal (PuTTY / Tera Term, 115200, 8 data bits, no parity, 1 stop bit, no flow control).

## Wiring (PMODA / JA)
| Adapter | PYNQ-Z2 |
|---|---|
| RX | JA pin 1 (uart_tx_out) |
| TX | JA pin 2 (uart_rx_in) |
| GND | any GND |

## Program the FPGA
Hardware Manager, Open Target, Auto Connect, Program Device with the generated .bit.

## Tests
| # | Test | Expected | Result |
|---|---|---|---|
| 1 | After programming, LD0 | on (MMCM locked) | |
| 2 | SW0 = 1 (self-test), no cable, SW1 = 0 | LD1 blinks about 20 Hz, LD2 stays off, LD3 on | |
| 3 | Leave self-test running 5 minutes | LD2 still off | |
| 4 | SW0 = 0, terminal open, type a letter | the same letter appears (echo), LD1 toggles | |
| 5 | Type quickly / hold a key | no missing or wrong characters | |
| 6 | Paste a long text (about 1 kB) | echoed text identical | |
| 7 | Terminal still at 115200, set SW1 = 1 (9600), press BTN0, type | garbage (expected: baud mismatch), LD2 may light | |
| 8 | Set terminal to 9600 baud, type | echo works at 9600 | |
| 9 | Set SW1 = 0, terminal back to 115200, press BTN0 | LD2 clears, echo works again | |
| 10 | SW0 = 1 (self-test) with SW1 = 1 | LD1 blinks, LD2 off (self-test works at 9600 too) | |

## Optional measurements
- Scope or logic analyzer on uart_tx_out: bit time should be 8.64 us (115741 baud, +0.47 %).
- Measure the real bit time and compare with the calculation in the report.
