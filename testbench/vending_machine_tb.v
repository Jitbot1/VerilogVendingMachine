// Testbench: vending_machine_tb.v
// Description:
//   Comprehensive self-checking Verilog testbench for vending_machine_top.
//   Verifies all 10 required operational and corner-case scenarios, prints
//   PASS/FAIL per scenario, and dumps a VCD waveform for GTKWave analysis.

`timescale 1ns / 1ps

module vending_machine_tb;

    // DUT Inputs & Outputs
    reg        clk;
    reg        rst;
    reg  [1:0] product_sel;
    reg        select_btn;
    reg        coin_insert;
    reg  [3:0] coin_value;
    reg        buy_btn;
    reg        cancel_btn;

    wire [2:0] state;
    wire [1:0] active_product;
    wire [4:0] price;
    wire [4:0] balance;
    wire       sufficient_funds;
    wire       insufficient_funds;
    wire       dispense;
    wire [4:0] change_out;
    wire       change_valid;
    wire [4:0] refund_out;
    wire       refund_valid;
    wire       insufficient_err;
    wire       overflow_err;
    wire       invalid_coin;
    wire       tx_complete;
    wire       tx_success;
    wire       tx_cancelled;
    wire [7:0] tx_count;
    wire [6:0] seg_tens;
    wire [6:0] seg_ones;

    // State constants matching vending_fsm.v
    localparam [2:0]
        STATE_IDLE     = 3'b000,
        STATE_SELECT   = 3'b001,
        STATE_PAYMENT  = 3'b010,
        STATE_VERIFY   = 3'b011,
        STATE_DISPENSE = 3'b100,
        STATE_CHANGE   = 3'b101,
        STATE_REFUND   = 3'b110,
        STATE_COMPLETE = 3'b111;

    // Product constants
    localparam [1:0]
        PROD_CHIPS   = 2'b00, // $2
        PROD_SODA    = 2'b01, // $3
        PROD_CANDY   = 2'b10, // $1
        PROD_COOKIES = 2'b11; // $4

    integer pass_count;
    integer fail_count;
    integer scenario_errors;

    // Device Under Test (DUT)
    vending_machine_top dut (
        .clk                (clk),
        .rst                (rst),
        .product_sel        (product_sel),
        .select_btn         (select_btn),
        .coin_insert        (coin_insert),
        .coin_value         (coin_value),
        .buy_btn            (buy_btn),
        .cancel_btn         (cancel_btn),
        .state              (state),
        .active_product     (active_product),
        .price              (price),
        .balance            (balance),
        .sufficient_funds   (sufficient_funds),
        .insufficient_funds (insufficient_funds),
        .dispense           (dispense),
        .change_out         (change_out),
        .change_valid       (change_valid),
        .refund_out         (refund_out),
        .refund_valid       (refund_valid),
        .insufficient_err   (insufficient_err),
        .overflow_err       (overflow_err),
        .invalid_coin       (invalid_coin),
        .tx_complete        (tx_complete),
        .tx_success         (tx_success),
        .tx_cancelled       (tx_cancelled),
        .tx_count           (tx_count),
        .seg_tens           (seg_tens),
        .seg_ones           (seg_ones)
    );

    // 100 MHz virtual clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Helper Tasks (Inputs driven at negedge clk for glitch-free sampling)
    task clear_inputs;
        begin
            select_btn  = 1'b0;
            coin_insert = 1'b0;
            coin_value  = 4'd0;
            buy_btn     = 1'b0;
            cancel_btn  = 1'b0;
        end
    endtask

    task apply_reset;
        begin
            @(negedge clk);
            rst = 1'b1;
            product_sel = PROD_CHIPS;
            clear_inputs();
            @(posedge clk); #1;
            @(negedge clk);
            rst = 1'b0;
            @(posedge clk); #1;
        end
    endtask

    task select_product;
        input [1:0] prod;
        begin
            @(negedge clk);
            product_sel = prod;
            select_btn  = 1'b1;
            @(posedge clk); #1;
            clear_inputs();
        end
    endtask

    task insert_coin;
        input [3:0] amount;
        begin
            @(negedge clk);
            coin_value  = amount;
            coin_insert = 1'b1;
            @(posedge clk); #1;
            clear_inputs();
        end
    endtask

    task press_buy;
        begin
            @(negedge clk);
            buy_btn = 1'b1;
            @(posedge clk); #1;
            clear_inputs();
        end
    endtask

    task press_cancel;
        begin
            @(negedge clk);
            cancel_btn = 1'b1;
            @(posedge clk); #1;
            clear_inputs();
        end
    endtask

    task check_cond;
        input        cond;
        input [8*64-1:0] msg;
        begin
            if (!cond) begin
                $display("    [ASSERTION FAILED @ %0t] %0s", $time, msg);
                scenario_errors = scenario_errors + 1;
            end
        end
    endtask

    task report_scenario;
        input integer num;
        input [8*64-1:0] title;
        begin
            if (scenario_errors == 0) begin
                $display("PASS | Scenario %0d: %0s", num, title);
                pass_count = pass_count + 1;
            end else begin
                $display("FAIL | Scenario %0d: %0s (%0d errors)", num, title, scenario_errors);
                fail_count = fail_count + 1;
            end
        end
    endtask

    reg [8*128-1:0] vcd_path;

    // Main Verification Sequence
    initial begin
        if (!$value$plusargs("VCD_PATH=%s", vcd_path)) begin
            vcd_path = "simulation/waveforms/vending_machine.vcd";
        end
        $dumpfile(vcd_path);
        $dumpvars(0, vending_machine_tb);

        pass_count = 0;
        fail_count = 0;
        rst        = 1'b0;
        product_sel = PROD_CHIPS;
        clear_inputs();

        $display("====================================================================");
        $display("  Verilog Digital Vending Machine Simulator - Testbench Execution   ");
        $display("====================================================================");

        // Scenario 1: Successful purchase with exact payment
        //   Select Chips ($2), insert $1 + $1 = $2, Buy -> Dispense, Change=$0
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_CHIPS);
        check_cond(state == STATE_SELECT && price == 5'd2, "Expected SELECT state and $2 price");
        insert_coin(4'd1);
        insert_coin(4'd1);
        check_cond(state == STATE_PAYMENT && balance == 5'd2, "Expected PAYMENT state and $2 balance");
        press_buy();
        check_cond(state == STATE_VERIFY, "Expected VERIFY state");
        @(posedge clk); #1; // VERIFY -> DISPENSE
        check_cond(state == STATE_DISPENSE && dispense == 1'b1, "Expected DISPENSE state and dispense=1");
        @(posedge clk); #1; // DISPENSE -> CHANGE
        check_cond(state == STATE_CHANGE && change_valid == 1'b1 && change_out == 5'd0, "Expected CHANGE=0");
        check_cond(tx_count == 8'd1, "Expected tx_count=1 after dispense");
        @(posedge clk); #1; // CHANGE -> COMPLETE
        check_cond(state == STATE_COMPLETE && tx_complete == 1'b1 && tx_success == 1'b1 && balance == 5'd0,
                   "Expected COMPLETE with tx_success=1 and balance=0");
        @(posedge clk); #1; // COMPLETE -> IDLE
        check_cond(state == STATE_IDLE, "Expected return to IDLE");
        report_scenario(1, "Successful purchase with exact payment (Chips $2)");

        // Scenario 2: Successful purchase with excess payment
        //   Select Cookies ($4), insert $10, Buy -> Dispense, Change=$6
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_COOKIES);
        insert_coin(4'd10);
        check_cond(balance == 5'd10 && sufficient_funds == 1'b1, "Expected $10 balance and sufficient_funds=1");
        press_buy();
        @(posedge clk); #1; // DISPENSE
        check_cond(state == STATE_DISPENSE && dispense == 1'b1, "Expected DISPENSE");
        @(posedge clk); #1; // CHANGE
        check_cond(state == STATE_CHANGE && change_valid == 1'b1 && change_out == 5'd6, "Expected $6 change");
        @(posedge clk); #1; // COMPLETE
        check_cond(state == STATE_COMPLETE && tx_success == 1'b1 && balance == 5'd0, "Expected COMPLETE");
        @(posedge clk); #1; // IDLE
        check_cond(state == STATE_IDLE && tx_count == 8'd1, "Expected IDLE and tx_count=1");
        report_scenario(2, "Successful purchase with excess payment (Cookies $4, paid $10)");

        // Scenario 3: Insufficient payment followed by top-up
        //   Select Soda ($3), insert $1, Buy -> rejected back to PAYMENT, then +$5 -> succeeds ($3 change)
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_SODA);
        insert_coin(4'd1);
        check_cond(insufficient_funds == 1'b1, "Expected insufficient_funds=1");
        press_buy();
        check_cond(state == STATE_VERIFY, "Expected VERIFY");
        @(posedge clk); #1; // VERIFY -> PAYMENT with insufficient_err
        check_cond(state == STATE_PAYMENT && insufficient_err == 1'b1 && dispense == 1'b0,
                   "Expected rejection back to PAYMENT with insufficient_err=1");
        insert_coin(4'd5); // Balance becomes $6
        check_cond(balance == 5'd6 && sufficient_funds == 1'b1, "Expected $6 balance");
        press_buy();
        @(posedge clk); #1; // DISPENSE
        check_cond(state == STATE_DISPENSE && dispense == 1'b1, "Expected DISPENSE after top-up");
        @(posedge clk); #1; // CHANGE
        check_cond(change_valid == 1'b1 && change_out == 5'd3, "Expected $3 change");
        @(posedge clk); #1; // COMPLETE
        @(posedge clk); #1; // IDLE
        check_cond(state == STATE_IDLE, "Expected IDLE");
        report_scenario(3, "Insufficient payment rejection and recovery");

        // Scenario 4: Multiple coin insertions ($1 + $5 + $10 = $16)
        //   Verify 7-segment BCD outputs for $16 (tens=1, ones=6) and purchase Chips ($2) -> $14 change
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_CHIPS);
        insert_coin(4'd1);
        insert_coin(4'd5);
        insert_coin(4'd10);
        check_cond(balance == 5'd16, "Expected $16 accumulated balance");
        check_cond(seg_tens == 7'b0110000 && seg_ones == 7'b1011111,
                   "Expected 7-seg pattern for 1 and 6");
        press_buy();
        @(posedge clk); #1; // DISPENSE
        @(posedge clk); #1; // CHANGE
        check_cond(change_out == 5'd14 && change_valid == 1'b1, "Expected $14 change");
        @(posedge clk); #1; // COMPLETE
        @(posedge clk); #1; // IDLE
        report_scenario(4, "Multiple coin insertions ($1+$5+$10=$16) & 7-seg check");

        // Scenario 5: Cancellation before payment
        //   Select Candy ($1), balance=$0, Cancel -> REFUND ($0) -> COMPLETE (tx_cancelled=1) -> IDLE
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_CANDY);
        check_cond(state == STATE_SELECT && balance == 5'd0, "Expected SELECT with $0 balance");
        press_cancel();
        check_cond(state == STATE_REFUND, "Expected REFUND state");
        @(posedge clk); #1; // REFUND -> COMPLETE
        check_cond(state == STATE_COMPLETE && refund_valid == 1'b1 && refund_out == 5'd0,
                   "Expected refund_valid=1 and refund_out=0");
        check_cond(tx_complete == 1'b1 && tx_cancelled == 1'b1 && tx_count == 8'd0,
                   "Expected tx_cancelled=1 and tx_count=0");
        @(posedge clk); #1; // COMPLETE -> IDLE
        check_cond(state == STATE_IDLE, "Expected IDLE");
        report_scenario(5, "Cancellation before payment");

        // Scenario 6: Cancellation after partial payment
        //   Select Cookies ($4), insert $1 + $1 = $2, Cancel -> REFUND ($2) -> COMPLETE -> IDLE
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_COOKIES);
        insert_coin(4'd1);
        insert_coin(4'd1);
        check_cond(balance == 5'd2, "Expected $2 balance before cancel");
        press_cancel();
        check_cond(state == STATE_REFUND, "Expected REFUND state");
        @(posedge clk); #1; // REFUND -> COMPLETE
        check_cond(state == STATE_COMPLETE && refund_valid == 1'b1 && refund_out == 5'd2 && balance == 5'd0,
                   "Expected refund_out=$2 and cleared balance");
        check_cond(tx_cancelled == 1'b1 && tx_count == 8'd0, "Expected tx_cancelled=1 and tx_count=0");
        @(posedge clk); #1; // COMPLETE -> IDLE
        check_cond(state == STATE_IDLE, "Expected IDLE");
        report_scenario(6, "Cancellation after partial payment ($2 refunded)");

        // Scenario 7: Product selection changes mid-transaction
        //   Select Cookies ($4), insert $1 + $1 = $2, change selection to Candy ($1), Buy -> Change=$1
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_COOKIES);
        check_cond(price == 5'd4, "Initial price should be $4");
        insert_coin(4'd1);
        insert_coin(4'd1);
        select_product(PROD_CANDY);
        check_cond(active_product == PROD_CANDY && price == 5'd1 && balance == 5'd2,
                   "Updated price should be $1 while preserving $2 balance");
        press_buy();
        @(posedge clk); #1; // DISPENSE
        check_cond(dispense == 1'b1, "Expected DISPENSE");
        @(posedge clk); #1; // CHANGE
        check_cond(change_out == 5'd1 && change_valid == 1'b1, "Expected $1 change");
        @(posedge clk); #1; // COMPLETE
        @(posedge clk); #1; // IDLE
        report_scenario(7, "Product selection changes mid-transaction");

        // Scenario 8: Synchronous reset during active transaction
        //   Select Soda ($3), insert $5, assert rst -> immediately IDLE, balance=0, tx_count=0
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_SODA);
        insert_coin(4'd5);
        check_cond(state == STATE_PAYMENT && balance == 5'd5, "Expected active PAYMENT with $5");
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk); #1;
        check_cond(state == STATE_IDLE && balance == 5'd0 && tx_count == 8'd0 && dispense == 1'b0,
                   "Expected immediate synchronous reset to IDLE with zeroed registers");
        @(negedge clk);
        rst = 1'b0;
        @(posedge clk); #1;
        report_scenario(8, "Synchronous reset during active transaction");

        // Scenario 9: Consecutive transactions without reset in between
        //   Tx1: Chips ($2) with $5 -> change $3, tx_count=1
        //   Tx2: Soda ($3) with $10 -> change $7, tx_count=2
        scenario_errors = 0;
        apply_reset();
        // Transaction 1
        select_product(PROD_CHIPS);
        insert_coin(4'd5);
        press_buy();
        @(posedge clk); #1; // DISPENSE
        @(posedge clk); #1; // CHANGE
        check_cond(change_out == 5'd3 && tx_count == 8'd1, "Tx1 expected $3 change and tx_count=1");
        @(posedge clk); #1; // COMPLETE
        @(posedge clk); #1; // IDLE
        // Transaction 2 (no reset!)
        select_product(PROD_SODA);
        check_cond(change_valid == 1'b0 && change_out == 5'd0, "Previous change cleared on new Tx2 start");
        insert_coin(4'd10);
        press_buy();
        @(posedge clk); #1; // DISPENSE
        @(posedge clk); #1; // CHANGE
        check_cond(change_out == 5'd7 && tx_count == 8'd2, "Tx2 expected $7 change and tx_count=2");
        @(posedge clk); #1; // COMPLETE
        check_cond(tx_success == 1'b1 && balance == 5'd0, "Tx2 expected tx_success=1 and balance=0");
        @(posedge clk); #1; // IDLE
        report_scenario(9, "Consecutive transactions (tx_count increments 1 -> 2)");

        // Scenario 10: Maximum supported balance ($31), overflow guard & invalid coin
        //   Insert $10 + $10 + $10 + $1 = $31; insert $1 -> overflow_err=1;
        //   insert $2 -> invalid_coin=1; buy Cookies ($4) -> change=$27
        scenario_errors = 0;
        apply_reset();
        select_product(PROD_COOKIES);
        insert_coin(4'd10);
        insert_coin(4'd10);
        insert_coin(4'd10);
        insert_coin(4'd1);
        check_cond(balance == 5'd31 && overflow_err == 1'b0, "Expected exact max balance $31");
        check_cond(seg_tens == 7'b1111001 && seg_ones == 7'b0110000,
                   "Expected 7-seg pattern for 3 and 1");
        // Attempt overflow
        insert_coin(4'd1);
        check_cond(overflow_err == 1'b1 && balance == 5'd31,
                   "Expected overflow_err=1 and preserved $31 balance");
        // Attempt invalid coin ($2)
        insert_coin(4'd2);
        check_cond(invalid_coin == 1'b1 && balance == 5'd31,
                   "Expected invalid_coin=1 and preserved $31 balance");
        // Complete purchase from max balance
        press_buy();
        @(posedge clk); #1; // DISPENSE
        @(posedge clk); #1; // CHANGE
        check_cond(change_out == 5'd27 && change_valid == 1'b1, "Expected $27 change ($31 - $4)");
        @(posedge clk); #1; // COMPLETE
        @(posedge clk); #1; // IDLE
        report_scenario(10, "Maximum balance ($31), overflow guard & invalid coin");

        // Final Summary
        $display("====================================================================");
        $display("  SUMMARY: %0d PASSED, %0d FAILED (out of 10 scenarios)", pass_count, fail_count);
        $display("====================================================================");

        if (fail_count != 0) begin
            $fatal(1, "Testbench verification failed!");
        end

        $finish;
    end

endmodule
