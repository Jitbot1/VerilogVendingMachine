# Vending Machine FSM Specification

## 1. State Encoding (3-Bit Synchronous Binary)

| State Name | Binary Code | Description |
|---|---|---|
| `IDLE` | `3'b000` | Waiting for user interaction; balance cleared, outputs inactive. |
| `SELECT` | `3'b001` | Product selected or being changed; awaits coin insertion, purchase, or cancel. |
| `PAYMENT` | `3'b010` | Actively accepting virtual coins (`$1`, `$5`, `$10`) and accumulating balance. |
| `VERIFY` | `3'b011` | Evaluates `price_comparator` signals (`sufficient_funds` vs `insufficient_funds`). |
| `DISPENSE` | `3'b100` | Purchase authorized; asserts `dispense`, increments `tx_count`. |
| `CHANGE` | `3'b101` | Enables `change_calculator` (`balance - price`), latches `change_out`, clears balance. |
| `REFUND` | `3'b110` | Cancellation path; latches `refund_out = balance` and clears balance. |
| `COMPLETE` | `3'b111` | Holds final transaction status (`tx_success` / `tx_cancelled`) for 1 clock cycle, then returns to `IDLE`. |

---

## 2. State Transition Diagram

```
                     rst = 1 (from any state)
                                |
                                v
                         +-------------+
           +------------>| IDLE  (000) |<-----------------------------+
           |             +------+------+                              |
           |                    |                                     |
           |        select_btn  |  coin_insert                        |
           |          +---------+---------+                           |
           |          v                   v                           |
           |   +-------------+     +-------------+                    |
           |   | SELECT(001) |---->| PAYMENT(010)|<---+               |
           |   +------+------+     +------+------+    |               |
           |          |   |               |   |       |               |
           |          |   +---------------+---+       | insufficient  |
           |          |     buy_btn       |   cancel  | _funds        |
           |          |                   v   |       |               |
           |          |            +-------------+    |               |
           |          |            | VERIFY(011) |----+               |
           |          |            +------+------+                    |
           |          |                   | sufficient_funds          |
           |   cancel |                   v                           |
           |          |            +--------------+                   |
           |          |            | DISPENSE(100)|                   |
           |          |            +------+-------+                   |
           |          |                   | (unconditional)           |
           |          |                   v                           |
           |          |            +-------------+                    |
           |          |            | CHANGE(101) |                    |
           |          |            +------+------+                    |
           |          |                   |                           |
           |          v                   |                           |
           |   +-------------+            |                           |
           |   | REFUND(110) |            |                           |
           |   +------+------+            |                           |
           |          |                   |                           |
           |          +---------+---------+                           |
           |                    |                                     |
           |                    v                                     |
           |             +--------------+                             |
           +-------------| COMPLETE(111)|-----------------------------+
                         +--------------+
```

---

## 3. State Transition Table

| Current State | Condition (`rst = 0`) | Next State | Key Control Actions |
|---|---|---|---|
| `IDLE` | `cancel_btn` | `IDLE` | Clear outputs, wait |
| `IDLE` | `coin_insert` | `PAYMENT` | Accept coin into `coin_register` |
| `IDLE` | `select_btn` | `SELECT` | Register product selection |
| `IDLE` | `buy_btn` | `VERIFY` | Check balance (handles `$0` buy rejection) |
| `SELECT` | `cancel_btn` | `REFUND` | Cancel before payment (`refund_out = 0`) |
| `SELECT` | `coin_insert` | `PAYMENT` | Accept coin into `coin_register` |
| `SELECT` | `buy_btn` | `VERIFY` | Verify current balance against selected price |
| `SELECT` | otherwise | `SELECT` | Hold in `SELECT` (allows changing `product_sel`) |
| `PAYMENT` | `cancel_btn` | `REFUND` | Refund accumulated balance |
| `PAYMENT` | `buy_btn` | `VERIFY` | Proceed to payment verification |
| `PAYMENT` | otherwise | `PAYMENT` | Continue accepting coins / updating product |
| `VERIFY` | `sufficient_funds` | `DISPENSE` | Authorize purchase |
| `VERIFY` | `insufficient_funds` | `PAYMENT` | Assert `insufficient_err`, return to `PAYMENT` |
| `DISPENSE` | unconditional | `CHANGE` | Assert `dispense = 1`, increment `tx_count` |
| `CHANGE` | unconditional | `COMPLETE` | Enable `change_calculator`, clear `balance` |
| `REFUND` | unconditional | `COMPLETE` | Latch `refund_out = balance`, clear `balance` |
| `COMPLETE` | unconditional | `IDLE` | Signal `tx_complete`, return to `IDLE` |

---

## 4. Synchronous Reset Behavior

When `rst == 1` on `posedge clk`:
- `state` immediately resets to `IDLE (3'b000)`.
- `coin_register` clears `balance` to `5'd0`.
- `change_calculator` clears `change_out` to `5'd0` and `change_valid` to `1'b0`.
- `refund_out` clears to `5'd0` and `tx_count` clears to `8'd0`.
