# Verilog Digital Vending Machine Simulator

A 100% software-based, college-level sophomore Electrical Engineering Digital Logic Design project implementing an **8-state Finite State Machine (FSM) Digital Vending Machine** in synthesizable Verilog HDL, verified with **Icarus Verilog (`iverilog` / `vvp`)**, inspected via **GTKWave**, and operated through a **Python Tkinter GUI** that delegates all hardware decisions to the Verilog simulation.

---

## 1. Project Overview & Problem Statement

Digital vending machines are canonical examples of synchronous sequential systems combining combinational datapath circuits with a state-driven control unit. This project models a complete 4-product, multi-denomination vending machine strictly in hardware description language (Verilog HDL), ensuring:

- All monetary values use **5-bit unsigned integer binary** (`$0` to `$31`, no floating-point numbers).
- All transaction logic (price lookup, coin accumulation, overflow protection, comparator authorization, change subtraction, refunds, and FSM sequencing) executes inside Verilog modules.
- The Python Tkinter interface acts strictly as a virtual control panel and display monitor communicating over a CLI simulation bridge (`vvp`).

---

## 2. System Architecture & Block Diagram

```
                         +---------------------------------------------------+
                         |              vending_machine_top                  |
                         |                                                   |
   product_sel[1:0] ---->|---> [ Product Selector (4:1 MUX) ]                |
                         |            | price[4:0]                           |
                         |            v                                      |
   coin_value[3:0]  ---->|---> [ Coin Register ] ---> balance[4:0] ----+     |
   coin_insert      ---->|       (5-bit Reg +                          |     |
                         |        Overflow Guard)                      |     |
                         |            ^                                |     |
                         |            | clear_balance                  |     |
                         |            |                                v     |
                         |     +------+------+                 [ Price Comparator ]
                         |     |             |                   |            |
                         |     |             |     sufficient ---+            |
                         |     |             |     insufficient               |
                         |     |             v                                |
   select_btn       ---->|---> |      [ Vending FSM ] <-----------------------+
   buy_btn          ---->|     |      (8 States, 3-bit)
   cancel_btn       ---->|     |             |
   clk, rst         ---->|     +------+------+
                         |            | calc_change, refund_en
                         |            v
                         |     [ Change Calculator ] ---> change_out[4:0]
                         |     (5-bit Subtractor)
                         |                                                   |
                         |     [ Seven-Segment Decoders ] -> seg_tens/ones   |
                         |     [ Transaction Counter    ] -> tx_count[7:0]   |
                         +---------------------------------------------------+
```

Detailed port specifications are documented in [`docs/architecture.md`](docs/architecture.md).

---

## 3. FSM State Diagram & Encoding

The control unit (`rtl/vending_fsm.v`) implements 8 synchronous states using 3-bit binary encoding:

| State | Encoding | Purpose |
|---|---|---|
| `IDLE` | `3'b000` | Default waiting state after reset or completed transaction |
| `SELECT` | `3'b001` | Product selection or re-selection prior to payment |
| `PAYMENT` | `3'b010` | Accumulating `$1`, `$5`, `$10` virtual coins |
| `VERIFY` | `3'b011` | Inspecting `price_comparator` (`sufficient_funds` vs `insufficient_funds`) |
| `DISPENSE` | `3'b100` | Asserting `dispense`, latching change calculation, incrementing `tx_count` |
| `CHANGE` | `3'b101` | Clearing `coin_register` balance after change capture |
| `REFUND` | `3'b110` | Latching `refund_out = balance` and clearing balance on cancel |
| `COMPLETE` | `3'b111` | Signaling `tx_complete` (`tx_success` / `tx_cancelled`) for 1 cycle before `IDLE` |

```
   rst=1 --> [ IDLE ] --select_btn--> [ SELECT ] --coin_insert--> [ PAYMENT ]
                ^                         |  |                       |   ^
                |                  cancel |  +--buy_btn--+   buy_btn |   | insufficient_funds
                |                         v              v           v   |
                |                    [ REFUND ]       [ VERIFY ] --------+
                |                         |              | sufficient_funds
                |                         |              v
                |                         |          [ DISPENSE ]
                |                         |              |
                |                         v              v
                +------------------- [ COMPLETE ] <--- [ CHANGE ]
```

Full transition tables are available in [`docs/fsm_diagram.md`](docs/fsm_diagram.md).

---

## 4. Truth Tables

### Product Selection Table (`product_selector.v`)
| `product_sel[1:0]` | Product | Price (Decimal) | `price[4:0]` |
|---|---|---|---|
| `2'b00` | Chips | `$2` | `5'b00010` |
| `2'b01` | Soda | `$3` | `5'b00011` |
| `2'b10` | Candy | `$1` | `5'b00001` |
| `2'b11` | Cookies | `$4` | `5'b00100` |

### Supported Coin Table (`coin_register.v`)
| `coin_value[3:0]` | Denomination | Accepted? | Behavior |
|---|---|---|---|
| `4'd1` | `$1` | Yes | Added if `balance + 1 <= 31` |
| `4'd5` | `$5` | Yes | Added if `balance + 5 <= 31` |
| `4'd10` | `$10` | Yes | Added if `balance + 10 <= 31` |
| Other | Invalid | No | Ignored; pulses `invalid_coin = 1` |

### Seven-Segment Display Truth Table (`seven_segment_decoder.v`, active-high `{a,b,c,d,e,f,g}`)
| `bin_in[3:0]` | Digit | `seg[6:0]` |
|---|---|---|
| `4'h0` | `0` | `7'b1111110` |
| `4'h1` | `1` | `7'b0110000` |
| `4'h2` | `2` | `7'b1101101` |
| `4'h3` | `3` | `7'b1111001` |
| `4'h4` | `4` | `7'b0110011` |
| `4'h5` | `5` | `7'b1011011` |
| `4'h6` | `6` | `7'b1011111` |
| `4'h7` | `7` | `7'b1110000` |
| `4'h8` | `8` | `7'b1111111` |
| `4'h9` | `9` | `7'b1111011` |

---

## 5. Digital Logic Concepts Demonstrated

| Concept | Module(s) | Implementation Detail |
|---|---|---|
| **Multiplexer** | `rtl/product_selector.v` | 4-to-1 combinational MUX (`case (product_sel)`) selecting binary product price |
| **Combinational Logic** | `product_selector.v`, `price_comparator.v`, `seven_segment_decoder.v` | `always @(*)` blocks with complete assignments to avoid latch inference |
| **Sequential Logic & Flip-Flops** | `coin_register.v`, `vending_fsm.v`, `change_calculator.v`, `vending_machine_top.v` | `always @(posedge clk)` registers storing state, balance, change, refund, and product |
| **Binary Addition & Overflow Guard** | `rtl/coin_register.v` | 6-bit intermediate adder (`{1'b0, balance} + {2'b00, coin_value}`) blocking sums `> 31` |
| **Magnitude Comparator** | `rtl/price_comparator.v` | Unsigned comparison (`balance >= price`) driving `sufficient_funds` / `insufficient_funds` |
| **Binary Subtraction** | `rtl/change_calculator.v` | Gated unsigned difference (`balance - price`) executed only when authorized |
| **Counters** | `rtl/vending_machine_top.v` | 8-bit synchronous `tx_count` incrementing on each `DISPENSE` cycle |
| **Synchronous Reset** | All sequential RTL modules | `if (rst)` resets all flip-flops deterministically on `posedge clk` |

---

## 6. Repository Structure

```text
verilog-vending-machine/
├── rtl/
│   ├── product_selector.v
│   ├── coin_register.v
│   ├── price_comparator.v
│   ├── change_calculator.v
│   ├── vending_fsm.v
│   ├── vending_machine_top.v
│   └── seven_segment_decoder.v
├── testbench/
│   ├── vending_machine_tb.v
│   └── vending_cli_runner.v
├── python/
│   ├── simulator_interface.py
│   └── vending_gui.py
├── simulation/
│   └── waveforms/
├── docs/
│   ├── architecture.md
│   ├── fsm_diagram.md
│   └── test_results.md
└── README.md
```

---

## 7. Simulation & Testbench Instructions

Run from inside `verilog-vending-machine/`:

```bash
# 1. Compile all RTL modules and the self-checking testbench
iverilog -Wall -g2005 -o simulation/vending_machine_tb.vvp \
  rtl/product_selector.v \
  rtl/coin_register.v \
  rtl/price_comparator.v \
  rtl/change_calculator.v \
  rtl/seven_segment_decoder.v \
  rtl/vending_fsm.v \
  rtl/vending_machine_top.v \
  testbench/vending_machine_tb.v

# 2. Execute the simulation and generate the VCD waveform
vvp simulation/vending_machine_tb.vvp
```

### Verified Testbench Results
All 10 test scenarios executed and passed (`0` compiler warnings, `10 PASSED, 0 FAILED`):

1. **PASS** — Successful purchase with exact payment (Chips `$2`)
2. **PASS** — Successful purchase with excess payment (Cookies `$4`, paid `$10`, change `$6`)
3. **PASS** — Insufficient payment rejection (`$1 < $3`) and recovery (`+$5`, change `$3`)
4. **PASS** — Multiple coin insertions (`$1 + $5 + $10 = $16`) & 7-segment BCD check
5. **PASS** — Cancellation before payment (`refund_out = $0`, `tx_cancelled = 1`)
6. **PASS** — Cancellation after partial payment (`$2` refunded, balance cleared)
7. **PASS** — Product selection changes mid-transaction (`Cookies $4` -> `Candy $1`)
8. **PASS** — Synchronous reset during active transaction
9. **PASS** — Consecutive transactions (`tx_count` increments `1 -> 2`)
10. **PASS** — Maximum balance (`$31`), overflow guard (`+$1` blocked), and invalid coin (`$2` rejected)

---

## 8. GTKWave Waveform Analysis

After running `vvp simulation/vending_machine_tb.vvp`, open the generated VCD waveform (`simulation/waveforms/vending_machine.vcd`):

```bash
gtkwave simulation/waveforms/vending_machine.vcd
```

Key waveform behaviors to inspect:
- **Exact & Excess Purchases:** Observe `state[2:0]` stepping `000 (IDLE) -> 001 (SELECT) -> 010 (PAYMENT) -> 011 (VERIFY) -> 100 (DISPENSE) -> 101 (CHANGE) -> 111 (COMPLETE) -> 000 (IDLE)`, `dispense` pulsing for 1 cycle, and `change_out` latching `balance - price` before `balance` clears.
- **Insufficient Funds:** Observe `VERIFY (011)` returning to `PAYMENT (010)` with `insufficient_err = 1` and `dispense = 0`.
- **Overflow Protection:** In Scenario 10, observe `balance = 31`, `overflow_err = 1` when `$1` is inserted, and `balance` remaining `31` without wrapping to `0`.

---

## 9. Python Tkinter GUI Instructions

Ensure `iverilog`, `vvp`, and `python3-tk` are installed, then run from inside `verilog-vending-machine/`:

```bash
python3 python/vending_gui.py
```

How it works:
- Clicking **Select Product**, **Insert Coin**, **Purchase (BUY)**, **Cancel & Refund**, or **Hardware Reset** records a clock-cycle stimulus vector in `python/simulator_interface.py`.
- `simulator_interface.py` executes `vvp simulation/vending_cli.vvp +STIM_FILE=<vectors>` and parses the hardware stdout trace.
- The GUI renders the current FSM state, balance, 7-segment display bits (`seg_tens` / `seg_ones`), change/refund registers, transaction count, and cycle-by-cycle Verilog trace.
