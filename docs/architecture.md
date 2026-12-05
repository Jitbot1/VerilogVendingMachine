# System Architecture: Verilog Digital Vending Machine Simulator

## 1. Architectural Overview

The Digital Vending Machine Simulator follows a classic **Datapath + Control Unit (FSM)** digital system architecture, written entirely in synthesizable Verilog HDL. All arithmetic, comparisons, state transitions, and authorization decisions occur inside the Verilog hardware modules. The Python Tkinter frontend acts strictly as a virtual test fixture and display panel that sends stimulus vectors to the compiled Verilog simulation (`vvp`) and parses the resulting hardware signals.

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
                         |            | auth_dispense, calc_change, do_refund
                         |            v
                         |     [ Change Calculator ] ---> change_out[4:0]
                         |     (5-bit Subtractor)
                         |                                                   |
                         |     [ Seven-Segment Decoder ] ---> seg_balance[6:0]
                         |     [ Transaction Counter   ] ---> tx_count[7:0]
                         +---------------------------------------------------+
```

---

## 2. Number Representation & Encoding

All monetary values use **5-bit unsigned integer binary** (`[4:0]`), representing whole dollar amounts from `$0` (`5'd0`) up to a maximum supported balance of **`$31` (`5'd31`)**. No floating-point arithmetic is used anywhere in the system.

### Product Encoding (`product_sel[1:0]`)
| Product | Binary (`product_sel`) | Price (Decimal) | Price (5-bit Binary) |
|---|---|---|---|
| Chips | `2'b00` | `$2` | `5'b00010` |
| Soda | `2'b01` | `$3` | `5'b00011` |
| Candy | `2'b10` | `$1` | `5'b00001` |
| Cookies | `2'b11` | `$4` | `5'b00100` |

### Valid Coin Inputs (`coin_value[3:0]`)
| Coin Denomination | Binary (`coin_value`) | Valid Flag |
|---|---|---|
| `$1` | `4'b0001` (`4'd1`) | Valid |
| `$5` | `4'b0101` (`4'd5`) | Valid |
| `$10` | `4'b1010` (`4'd10`) | Valid |
| Any other value | e.g., `4'd0`, `4'd2`, `4'd15` | Invalid (ignored; sets `invalid_coin`) |

---

## 3. Module Hierarchy & Port Specifications

### A. `product_selector.v` (Combinational 4-to-1 Multiplexer)
- **Inputs:** `product_sel[1:0]`
- **Outputs:** `price[4:0]`
- **Concept:** Pure combinational `always @(*)` case/MUX mapping the 2-bit select line to the 5-bit product price.

### B. `coin_register.v` (Sequential Accumulator + Overflow Guard)
- **Inputs:** `clk`, `rst`, `coin_insert`, `coin_value[3:0]`, `clear_balance`, `accept_coins`
- **Outputs:** `balance[4:0]`, `overflow_err`, `invalid_coin`
- **Concept:** Sequential D flip-flops (`always @(posedge clk)`) with synchronous reset. Uses a **6-bit intermediate adder** (`{1'b0, balance} + {2'b00, coin_value}`) to detect carry-out/overflow past `$31` (`sum > 6'd31`). On overflow, the stored balance is preserved rather than wrapping around.

### C. `price_comparator.v` (Combinational Magnitude Comparator)
- **Inputs:** `balance[4:0]`, `price[4:0]`
- **Outputs:** `sufficient_funds`, `insufficient_funds`
- **Concept:** Pure combinational relational logic (`balance >= price` and `balance < price`).

### D. `change_calculator.v` (Gated Binary Subtractor)
- **Inputs:** `clk`, `rst`, `calc_enable`, `balance[4:0]`, `price[4:0]`
- **Outputs:** `change_out[4:0]`, `change_valid`
- **Concept:** Binary subtraction (`balance - price`) gated by `calc_enable` (only asserted by the FSM after purchase authorization) and safely guarded by `balance >= price` so unsigned underflow cannot occur.

### E. `vending_fsm.v` (8-State Synchronous Control Unit)
- **Inputs:** `clk`, `rst`, `select_btn`, `coin_insert`, `buy_btn`, `cancel_btn`, `sufficient_funds`, `insufficient_funds`, `balance[4:0]`
- **Outputs:** `state[2:0]`, `accept_coins`, `clear_balance`, `dispense`, `calc_change`, `refund_en`, `insufficient_err`, `tx_complete`, `tx_success`, `tx_cancelled`
- **Concept:** Explicit 3-register design (Next-State combinational logic, Synchronous State Register flip-flops, and Output decoding logic).

### F. `seven_segment_decoder.v` (Combinational Display Decoder)
- **Inputs:** `bin_in[3:0]` (4-bit digit `0`–`9` or `0`–`F`)
- **Outputs:** `seg[6:0]` (active-low or active-high 7-segment pattern `a..g`)
- **Concept:** Combinational truth-table lookup mapping binary digits to 7-segment display LED patterns.

### G. `vending_machine_top.v` (Top-Level Structural Integration)
- Instantiates and interconnects all sub-modules.
- Maintains a **sequential 8-bit transaction counter (`tx_count[7:0]`)** that increments on every `DISPENSE` event, plus registered `refund_out[4:0]` and `active_product[1:0]` outputs for deterministic observation in simulation and the GUI.

---

## 4. Python-to-Verilog Communication Contract

To guarantee that Python never duplicates or overrides hardware decision logic:
1. Python collects user button clicks (select product, insert `$1`/`$5`/`$10`, buy, cancel, reset) as a sequence of clock-cycle stimulus commands.
2. Python invokes a lightweight Verilog runner wrapper (compiled via `iverilog` and executed with `vvp`) that drives the stimulus sequence into `vending_machine_top` on each `posedge clk`.
3. `vvp` prints the exact hardware outputs (`state`, `balance`, `price`, `dispense`, `change_out`, `refund_out`, `sufficient_funds`, `insufficient_err`, `overflow_err`, `tx_count`, `seg_ones`, `seg_tens`) after every cycle.
4. Python parses that stdout stream and updates the Tkinter display strictly as a passive viewer.
