// Module: vending_machine_top.v
// Description:
//   Top-level structural integration of the Digital Vending Machine Simulator.
//   Connects the datapath modules (product_selector, coin_register,
//   price_comparator, change_calculator, seven_segment_decoder) with the
//   8-state control unit (vending_fsm), plus registered product selection,
//   refund output register, and transaction counter.
//
// Digital Logic Concepts:
//   - Modular structural Verilog hierarchy
//   - Datapath + Control Unit integration
//   - Binary counter (tx_count)
//   - Binary-to-BCD splitting for dual 7-segment display drivers

`timescale 1ns / 1ps

module vending_machine_top (
    input  wire       clk,
    input  wire       rst,
    input  wire [1:0] product_sel,
    input  wire       select_btn,
    input  wire       coin_insert,
    input  wire [3:0] coin_value,
    input  wire       buy_btn,
    input  wire       cancel_btn,

    output wire [2:0] state,
    output reg  [1:0] active_product,
    output wire [4:0] price,
    output wire [4:0] balance,
    output wire       sufficient_funds,
    output wire       insufficient_funds,
    output wire       dispense,
    output wire [4:0] change_out,
    output wire       change_valid,
    output reg  [4:0] refund_out,
    output reg        refund_valid,
    output wire       insufficient_err,
    output wire       overflow_err,
    output wire       invalid_coin,
    output wire       tx_complete,
    output wire       tx_success,
    output wire       tx_cancelled,
    output reg  [7:0] tx_count,
    output wire [6:0] seg_tens,
    output wire [6:0] seg_ones
);

    // Internal FSM-to-Datapath control wires
    wire accept_coins;
    wire allow_select;
    wire clear_balance;
    wire clear_tx_outputs;
    wire calc_change;
    wire refund_en;

    // Combinational BCD digits for dual 7-segment balance readout ($00-$31)
    reg [3:0] bcd_tens;
    reg [3:0] bcd_ones;

    // Sequential Registers: Active Product, Refund Register, Transaction Counter
    always @(posedge clk) begin
        if (rst) begin
            active_product <= 2'b00;
            refund_out     <= 5'd0;
            refund_valid   <= 1'b0;
            tx_count       <= 8'd0;
        end else begin
            // Update selected product whenever user presses select_btn in active entry states
            if (allow_select && select_btn) begin
                active_product <= product_sel;
            end

            // Capture refund amount during REFUND state, or clear on new transaction start
            if (refund_en) begin
                refund_out   <= balance;
                refund_valid <= 1'b1;
            end else if (clear_tx_outputs) begin
                refund_out   <= 5'd0;
                refund_valid <= 1'b0;
            end

            // Counter tracking total completed purchases
            if (dispense) begin
                tx_count <= tx_count + 8'd1;
            end
        end
    end

    // Combinational Binary-to-BCD Splitter (0..31 -> Tens & Ones, no divider)
    always @(*) begin
        if (balance >= 5'd30) begin
            bcd_tens = 4'd3;
            bcd_ones = balance - 5'd30;
        end else if (balance >= 5'd20) begin
            bcd_tens = 4'd2;
            bcd_ones = balance - 5'd20;
        end else if (balance >= 5'd10) begin
            bcd_tens = 4'd1;
            bcd_ones = balance - 5'd10;
        end else begin
            bcd_tens = 4'd0;
            bcd_ones = balance[3:0];
        end
    end

    // Submodule Instantiations
    product_selector u_product_selector (
        .product_sel (active_product),
        .price       (price)
    );

    coin_register #(
        .MAX_BALANCE (5'd31)
    ) u_coin_register (
        .clk           (clk),
        .rst           (rst),
        .accept_coins  (accept_coins),
        .clear_balance (clear_balance),
        .coin_insert   (coin_insert),
        .coin_value    (coin_value),
        .balance       (balance),
        .overflow_err  (overflow_err),
        .invalid_coin  (invalid_coin)
    );

    price_comparator u_price_comparator (
        .balance            (balance),
        .price              (price),
        .sufficient_funds   (sufficient_funds),
        .insufficient_funds (insufficient_funds)
    );

    change_calculator u_change_calculator (
        .clk          (clk),
        .rst          (rst),
        .calc_enable  (calc_change),
        .clear_change (clear_tx_outputs),
        .balance      (balance),
        .price        (price),
        .change_out   (change_out),
        .change_valid (change_valid)
    );

    vending_fsm u_vending_fsm (
        .clk                (clk),
        .rst                (rst),
        .select_btn         (select_btn),
        .coin_insert        (coin_insert),
        .buy_btn            (buy_btn),
        .cancel_btn         (cancel_btn),
        .sufficient_funds   (sufficient_funds),
        .insufficient_funds (insufficient_funds),
        .state              (state),
        .accept_coins       (accept_coins),
        .allow_select       (allow_select),
        .clear_balance      (clear_balance),
        .clear_tx_outputs   (clear_tx_outputs),
        .dispense           (dispense),
        .calc_change        (calc_change),
        .refund_en          (refund_en),
        .insufficient_err   (insufficient_err),
        .tx_complete        (tx_complete),
        .tx_success         (tx_success),
        .tx_cancelled       (tx_cancelled)
    );

    seven_segment_decoder u_seg_tens (
        .bin_in (bcd_tens),
        .seg    (seg_tens)
    );

    seven_segment_decoder u_seg_ones (
        .bin_in (bcd_ones),
        .seg    (seg_ones)
    );

endmodule
