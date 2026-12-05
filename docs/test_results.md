# Simulation & Verification Results

## 1. Environment & Toolchain

- **Verilog Compiler / Simulator:** Icarus Verilog version `11.0` (`iverilog -Wall -g2005` + `vvp`)
- **Python Bridge Runtime:** Python `3.11.2` + `tkinter` (`python3-tk`)
- **Waveform File:** `simulation/waveforms/vending_machine.vcd` (`2,522` lines, `32 KB`)

---

## 2. Verilog Compilation Check

Command executed:
```bash
iverilog -Wall -g2005 -o simulation/vending_machine_tb.vvp \
  rtl/product_selector.v \
  rtl/coin_register.v \
  rtl/price_comparator.v \
  rtl/change_calculator.v \
  rtl/seven_segment_decoder.v \
  rtl/vending_fsm.v \
  rtl/vending_machine_top.v \
  testbench/vending_machine_tb.v
```
Result: **0 errors, 0 warnings**.

---

## 3. Automated Testbench Output (10/10 Scenarios Passed)

Command executed:
```bash
vvp simulation/vending_machine_tb.vvp
```

Actual output:
```text
VCD info: dumpfile simulation/waveforms/vending_machine.vcd opened for output.
====================================================================
  Verilog Digital Vending Machine Simulator - Testbench Execution   
====================================================================
PASS | Scenario 1: Successful purchase with exact payment (Chips $2)
PASS | Scenario 2: Successful purchase with excess payment (Cookies $4, paid $10)
PASS | Scenario 3: Insufficient payment rejection and recovery
PASS | Scenario 4: Multiple coin insertions ($1+$5+$10=$16) & 7-seg check
PASS | Scenario 5: Cancellation before payment
PASS | Scenario 6: Cancellation after partial payment ($2 refunded)
PASS | Scenario 7: Product selection changes mid-transaction
PASS | Scenario 8: Synchronous reset during active transaction
PASS | Scenario 9: Consecutive transactions (tx_count increments 1 -> 2)
PASS | Scenario 10: Maximum balance ($31), overflow guard & invalid coin
====================================================================
  SUMMARY: 10 PASSED, 0 FAILED (out of 10 scenarios)
====================================================================
```

---

## 4. Python-to-Verilog CLI Interface Verification

Verified `python/simulator_interface.py` directly against `vvp simulation/vending_cli.vvp`:
- Confirmed `buy()` drives `buy_btn=1` and observes Verilog FSM transitions `["VERIFY", "DISPENSE", "CHANGE", "COMPLETE", "IDLE"]` with `change_out == 3` and `tx_count == 1`.
- Confirmed insufficient funds (`$1 < $3`) returns `INSUFF_ERR=1` from Verilog and returns to `PAYMENT`.
- Confirmed `cancel()` transitions through `["REFUND", "COMPLETE", "IDLE"]` and latches `refund_out == 10` while clearing `balance == 0`.
- Confirmed invalid coin (`$2`) and overflow (`$31 + $5`) are rejected inside `coin_register.v` without modifying `balance`.
- Result: **`PYTHON_INTERFACE_VERIFICATION: PASS`**.

---

## 5. GTKWave Waveform Inspection Guide

Open the generated waveform in GTKWave:
```bash
gtkwave simulation/waveforms/vending_machine.vcd
```

Recommended signal groups to add to the GTKWave trace view under `vending_machine_tb.dut`:
1. **Clock & Reset:** `clk`, `rst`
2. **Inputs:** `select_btn`, `product_sel[1:0]`, `coin_insert`, `coin_value[3:0]`, `buy_btn`, `cancel_btn`
3. **FSM & Datapath Status:** `state[2:0]` (set Data Format -> Binary or ASCII alias), `active_product[1:0]`, `price[4:0]` (Decimal), `balance[4:0]` (Decimal), `sufficient_funds`
4. **Transaction Outputs & Errors:** `dispense`, `change_out[4:0]`, `change_valid`, `refund_out[4:0]`, `refund_valid`, `insufficient_err`, `overflow_err`, `invalid_coin`, `tx_complete`, `tx_success`, `tx_cancelled`, `tx_count[7:0]`
5. **7-Segment Displays:** `seg_tens[6:0]`, `seg_ones[6:0]`
