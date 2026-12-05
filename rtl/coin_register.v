// Module: coin_register.v
// Description:
//   Sequential balance accumulator register with synchronous reset, clear,
//   valid coin checking ($1, $5, $10), and arithmetic overflow protection.
//   Uses a 6-bit intermediate adder so sums exceeding MAX_BALANCE ($31) are
//   rejected without 5-bit wrap-around.
// Digital Logic Concepts:
//   - Sequential logic & D flip-flops (always @(posedge clk))
//   - Binary addition (6-bit unsigned adder)
//   - Carry-out / overflow detection
//   - Synchronous reset and synchronous clear

`timescale 1ns / 1ps

module coin_register #(
    parameter [4:0] MAX_BALANCE = 5'd31
) (
    input  wire       clk,
    input  wire       rst,           
    input  wire       accept_coins,  
    input  wire       clear_balance,
    input  wire       coin_insert,   
    input  wire [3:0] coin_value,
    output reg  [4:0] balance,
    output reg        overflow_err,
    output reg        invalid_coin
);

    wire       coin_is_valid;
    wire [5:0] next_sum;
    wire       would_overflow;

    assign coin_is_valid  = (coin_value == 4'd1) ||
                            (coin_value == 4'd5) ||
                            (coin_value == 4'd10);
    assign next_sum       = {1'b0, balance} + {2'b00, coin_value};
    assign would_overflow = (next_sum > {1'b0, MAX_BALANCE});

    always @(posedge clk) begin
        if (rst) begin
            balance      <= 5'd0;
            overflow_err <= 1'b0;
            invalid_coin <= 1'b0;
        end else begin
            // Default error flags to 0 each cycle (single-cycle status pulses)
            overflow_err <= 1'b0;
            invalid_coin <= 1'b0;

            if (clear_balance) begin
                balance <= 5'd0;
            end else if (accept_coins && coin_insert) begin
                if (!coin_is_valid) begin
                    invalid_coin <= 1'b1;
                end else if (would_overflow) begin
                    overflow_err <= 1'b1; // Hold existing balance without wrapping
                end else begin
                    balance <= next_sum[4:0];
                end
            end
        end
    end

endmodule
