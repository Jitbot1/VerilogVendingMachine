// Testbench Driver: vending_cli_runner.v
// Description:
//   Lightweight Verilog simulation bridge used by the Python GUI interface.
//   Reads clock-cycle stimulus vectors from a text file (+STIM_FILE=<path>),
//   drives vending_machine_top synchronously on each clock edge, and prints
//   the resulting hardware signals on every cycle for Python to parse.
//
// Stimulus line format (7 integers per clock cycle):
//   <rst> <select_btn> <product_sel> <coin_insert> <coin_value> <buy_btn> <cancel_btn>

`timescale 1ns / 1ps

module vending_cli_runner;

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

    initial clk = 1'b0;
    always #5 clk = ~clk;

    reg [8*256-1:0] stim_path;
    integer fd;
    integer scan_rc;
    integer cycle;

    integer v_rst;
    integer v_sel_btn;
    integer v_prod;
    integer v_coin_ins;
    integer v_coin_val;
    integer v_buy;
    integer v_cancel;

    initial begin
        rst         = 1'b1;
        product_sel = 2'b00;
        select_btn  = 1'b0;
        coin_insert = 1'b0;
        coin_value  = 4'd0;
        buy_btn     = 1'b0;
        cancel_btn  = 1'b0;
        cycle       = 0;

        if (!$value$plusargs("STIM_FILE=%s", stim_path)) begin
            $display("ERROR: Missing +STIM_FILE=<path>");
            $finish;
        end

        fd = $fopen(stim_path, "r");
        if (fd == 0) begin
            $display("ERROR: Could not open stimulus file %0s", stim_path);
            $finish;
        end

        while (!$feof(fd)) begin
            scan_rc = $fscanf(
                fd, "%d %d %d %d %d %d %d\n",
                v_rst, v_sel_btn, v_prod, v_coin_ins, v_coin_val, v_buy, v_cancel
            );
            if (scan_rc == 7) begin
                @(negedge clk);
                rst         = v_rst[0];
                select_btn  = v_sel_btn[0];
                product_sel = v_prod[1:0];
                coin_insert = v_coin_ins[0];
                coin_value  = v_coin_val[3:0];
                buy_btn     = v_buy[0];
                cancel_btn  = v_cancel[0];

                @(posedge clk); #1;
                $display(
                    "CYCLE=%0d STATE=%0d PRODUCT=%0d PRICE=%0d BALANCE=%0d SUFF=%0d DISPENSE=%0d CHANGE=%0d CHANGE_VALID=%0d REFUND=%0d REFUND_VALID=%0d INSUFF_ERR=%0d OVERFLOW_ERR=%0d INVALID_COIN=%0d TX_COMPLETE=%0d TX_SUCCESS=%0d TX_CANCELLED=%0d TX_COUNT=%0d SEG_TENS=%b SEG_ONES=%b",
                    cycle, state, active_product, price, balance, sufficient_funds,
                    dispense, change_out, change_valid, refund_out, refund_valid,
                    insufficient_err, overflow_err, invalid_coin,
                    tx_complete, tx_success, tx_cancelled, tx_count, seg_tens, seg_ones
                );
                cycle = cycle + 1;
            end
        end

        $fclose(fd);
        $finish;
    end

endmodule
