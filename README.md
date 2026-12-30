# ALU on FPGA — Logic Design Project

![Language](https://img.shields.io/badge/Language-Verilog-blue)
![FPGA](https://img.shields.io/badge/Board-Intel%20DE10--Lite-0071C5)
![License](https://img.shields.io/badge/License-MIT-green)

> An 8-bit Arithmetic Logic Unit (ALU) implemented in pure synthesizable Verilog and deployed on an Intel DE10-Lite FPGA board.
> Supports **ADD**, **SUB**, **MUL**, and **MOV** operations with a 3-register file, status flags, and real-time 7-segment hex display output.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Project Structure](#project-structure)
- [Hardware Setup](#hardware-setup)
- [How to Use](#how-to-use)
- [Switch Mapping](#switch-mapping)
- [Output Indicators](#output-indicators)
- [Module Breakdown](#module-breakdown)
- [Block Diagram](#block-diagram)
- [Simulation](#simulation)
- [Authors](#authors)
- [License](#license)

---

## Overview

This project implements an interactive 8-bit ALU on an Intel DE10-Lite FPGA (or compatible board). The ALU selects operands from a 3-register file (`R0`, `R1`, `R2`) or a 4-bit immediate value via slide switches, computes the selected operation combinatorially, and displays the live result and status flags on the onboard 7-segment displays and LEDs. Pressing the debounced pushbutton (`KEY`) latches the current result back into the selected destination register.

---

## Features

- **4 ALU operations**: Addition (`ADD`), Subtraction (`SUB`), Multiplication (`MUL`), and Move (`MOV`)
- **8-bit datapath** with 9-bit internal result for carry/overflow detection
- **3 general-purpose registers**: `R0`, `R1`, `R2`
- **4-bit immediate input** via slide switches (`SW[3:0]`)
- **Status flags**: Carry/Borrow, Sign, and Zero displayed on `LEDR[2:0]`
- **7-segment hex display** showing the 8-bit result (`HEX1:HEX0`) and active operation (`HEX2`)
- **Synchronized & debounced write key**: 2-FF synchronizer + 10 ms debouncer (@ 50 MHz) with single-cycle falling-edge pulse generation
- **Pure synthesizable Verilog-2001** (no vendor IP cores) with a self-checking testbench

---

## Project Structure

```text
.
├── rtl/
│   ├── calcv2.v        # Top-level module — ALU controller, register file & debouncer
│   ├── adder.v         # 8-bit ripple-carry adder (built from 1-bit full_adder cells)
│   ├── subtractor.v    # 8-bit 2's complement subtractor
│   ├── multiply.v      # 4x4 shift-and-add multiplier (partial products)
│   └── hex_decoder.v   # 4-bit hex to active-low 7-segment decoder
├── tb/
│   └── alu_tb.v        # Self-checking Verilog testbench
├── .gitignore
├── LICENSE
└── README.md
```

---

## Hardware Setup

| Resource | Mapping |
| --- | --- |
| **Board** | Intel DE10-Lite (MAX 10) or compatible |
| **Clock** | `CLOCK_50` — 50 MHz onboard oscillator |
| **Switches** | `SW[9:0]` — Operation, operand, and immediate selection |
| **Button** | `KEY` — Active-low pushbutton to write result to register |
| **LEDs** | `LEDR[9:0]` — Status flags (`LEDR[2:0]`) |
| **Displays** | `HEX0` – `HEX5` — Active-low 7-segment displays |

> **Deployment:** Add all files under `rtl/` to an Intel Quartus Prime project, set `calcv2` as the top-level entity, assign DE10-Lite pins, compile, and program the generated `.sof` file onto the board.

---

## How to Use

1. **Select the operation** using `SW[9:8]`.
2. **Select Operand A source** using `SW[7:6]`.
3. **Select Operand B source / write destination** using `SW[5:4]`.
4. *(Optional)* When Operand A is in immediate mode (`SW[7:6] = 11`), set the 4-bit value on `SW[3:0]`.
5. **Read the live result** on `HEX1:HEX0`, the operation letter on `HEX2`, and the status flags on `LEDR[2:0]`.
6. **Press `KEY`** to latch the 8-bit result into the destination register selected by `SW[5:4]`.

---

## Switch Mapping

### `SW[9:8]` — Operation Select

| `SW[9:8]` | Operation | `HEX2` Display | Notes |
| :---: | :---: | :---: | --- |
| `00` | `ADD` | `A` | `A + B` (8-bit unsigned + carry) |
| `01` | `SUB` | `S` | `A - B` (8-bit 2's complement) |
| `10` | `MUL` | `N` | `A[3:0] * B[3:0]` (4x4 → 8-bit unsigned) |
| `11` | `MOV` | `E` | Pass `A` directly to output |

### `SW[7:6]` — Operand A Source

| `SW[7:6]` | Source |
| :---: | --- |
| `00` | Register `R0` |
| `01` | Register `R1` |
| `10` | Register `R2` |
| `11` | 4-bit immediate `{4'b0000, SW[3:0]}` |

### `SW[5:4]` — Operand B Source & Write Destination

| `SW[5:4]` | Operand B | Write Destination (on `KEY` press) |
| :---: | --- | --- |
| `00` | Register `R0` | `R0` |
| `01` | Register `R1` | `R1` |
| `10` | Register `R2` | `R2` |
| `11` | `8'h00` | *(no write)* |

---

## Output Indicators

### 7-Segment Displays

| Display | Function |
| :---: | --- |
| `HEX0` | Lower nibble of result (`alu_output[3:0]`) |
| `HEX1` | Upper nibble of result (`alu_output[7:4]`) |
| `HEX2` | Active operation indicator (`A` / `S` / `N` / `E`) |
| `HEX3`–`HEX5` | Off |

### Status LEDs

| LED | Flag | Condition |
| :---: | --- | --- |
| `LEDR[0]` | **Carry / Borrow** | `ADD` carry-out (`alu_output[8]`) or `SUB` borrow (`A < B`) |
| `LEDR[1]` | **Sign** | MSB of 8-bit result (`alu_output[7]`) |
| `LEDR[2]` | **Zero** | 8-bit result equals `8'h00` |

---

## Module Breakdown

- **`calcv2`** (`rtl/calcv2.v`) — Top-level controller. Instantiates all arithmetic and display sub-modules, manages the `R0`–`R2` register file, routes operands, computes status flags, and synchronizes/debounces `KEY` (parameterized via `DEBOUNCE_CYCLES`, defaulting to `500_000` for 10 ms at 50 MHz).
- **`adder` & `full_adder`** (`rtl/adder.v`) — 8-bit ripple-carry adder built from eight chained 1-bit `full_adder` instances via a `generate` loop, outputting a 9-bit sum where bit 8 is the carry-out.
- **`subtractor`** (`rtl/subtractor.v`) — 8-bit 2's complement subtractor that reuses `adder` by inverting `b` and asserting `cin = 1'b1`.
- **`multiply` & `partial_product`** (`rtl/multiply.v`) — 4-bit x 4-bit shift-and-add multiplier. Computes four shifted partial products using `partial_product` and sums them using three `adder` instances.
- **`hex_decoder`** (`rtl/hex_decoder.v`) — Combinational lookup table converting a 4-bit hex nibble (`0x0`–`0xF`) to an active-low 7-segment pattern for the DE10-Lite.

---

## Block Diagram

```text
SW[9:8] ──► Operation Select ─────────────────────────┐
                                                      ▼
SW[7:6] ──► Operand A MUX ──► operand_A ──┐      ┌─────────┐
                 ▲                        ├─────►│   ALU   │──► alu_output[8:0]
SW[3:0] ─────────┘ (Immediate)            │      └────┬────┘         │
                                          │           │         ┌────┴────┐
SW[5:4] ──► Operand B MUX ──► operand_B ──┘           │         │  Flags  │──► LEDR[2:0]
                                                      │         └─────────┘
KEY ──► 2-FF Sync + Debouncer ──► write_pulse ────────┤              │
                                                      ▼              ▼
                                              ┌──────────────┐  ┌─────────┐
                                              │ Register File│  │  HEX0   │
                                              │  R0  R1  R2  │  │  HEX1   │
                                              └──────────────┘  │  HEX2   │
                                                                └─────────┘
```

---

## Simulation

You can run the self-checking testbench using [Icarus Verilog](https://steveicarus.github.io/iverilog/):

```bash
iverilog -o alu_sim.vvp rtl/*.v tb/alu_tb.v
vvp alu_sim.vvp
```

---

## Authors

- Yehia Mahmoud
- Hashim Elhelo
- Mostafa Hany
- Yassen Mohammed

Built as a Logic Design course project.

---

## License

This project is licensed under the [MIT License](LICENSE).
