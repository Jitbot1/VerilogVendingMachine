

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
