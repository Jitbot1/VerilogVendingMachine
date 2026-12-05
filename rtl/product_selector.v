// Module: product_selector.v
// Description:
//   Combinational 4-to-1 multiplexer mapping a 2-bit binary product selection
//   to its corresponding integer price in 5-bit unsigned binary ($1 to $4).
//
// Digital Logic Concepts:
//   - Combinational logic (always @(*))
//   - 4-to-1 Multiplexer (MUX)
//   - Binary encoding

`timescale 1ns / 1ps

module product_selector (
    input  wire [1:0] product_sel, 
    output reg  [4:0] price
);

    always @(*) begin
        case (product_sel)
            2'b00:   price = 5'd2; // Chips   : $2
            2'b01:   price = 5'd3; // Soda    : $3
            2'b10:   price = 5'd1; // Candy   : $1
            2'b11:   price = 5'd4; // Cookies : $4
            default: price = 5'd0;
        endcase
    end

endmodule
