// Module: change_calculator.v
// Description:
//   Gated binary subtractor that calculates (balance - price) only when
//   calc_enable is asserted by the FSM after purchase authorization.
//   Stores the computed change in a register for stable readout.
//
// Digital Logic Concepts:
//   - Binary subtraction (unsigned difference)
//   - Gated datapath execution controlled by FSM
//   - Sequential output register with synchronous reset

`timescale 1ns / 1ps

module change_calculator (
    input  wire       clk,
    input  wire       rst,          
    input  wire       calc_enable,  
    input  wire       clear_change, 
    input  wire [4:0] balance,
    input  wire [4:0] price,
    output reg  [4:0] change_out,
    output reg        change_valid
);

    wire [4:0] raw_diff;
    assign raw_diff = (balance >= price) ? (balance - price) : 5'd0;

    always @(posedge clk) begin
        if (rst) begin
            change_out   <= 5'd0;
            change_valid <= 1'b0;
        end else if (clear_change) begin
            change_out   <= 5'd0;
            change_valid <= 1'b0;
        end else if (calc_enable && (balance >= price)) begin
            change_out   <= raw_diff;
            change_valid <= 1'b1;
        end
    end

endmodule
