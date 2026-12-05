// Module: price_comparator.v
// Description:
//   Combinational unsigned magnitude comparator comparing the accumulated
//   balance against the selected product price.
//
// Digital Logic Concepts:
//   - Combinational logic (always @(*))
//   - Unsigned binary magnitude comparator (>= and <)

`timescale 1ns / 1ps

module price_comparator (
    input  wire [4:0] balance,
    input  wire [4:0] price,
    output reg        sufficient_funds,
    output reg        insufficient_funds
);

    always @(*) begin
        if ((price != 5'd0) && (balance >= price)) begin
            sufficient_funds   = 1'b1;
            insufficient_funds = 1'b0;
        end else begin
            sufficient_funds   = 1'b0;
            insufficient_funds = 1'b1;
        end
    end

endmodule
