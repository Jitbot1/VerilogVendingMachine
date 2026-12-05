// Module: seven_segment_decoder.v
// Description:
//   Combinational decoder converting a 4-bit binary digit (0-9, A-F) into an
//   active-high 7-segment display pattern.
//   Segment bit order: seg[6:0] = {a, b, c, d, e, f, g}
//
//         aaa
//        f   b
//        f   b
//         ggg
//        e   c
//        e   c
//         ddd
//
// Digital Logic Concepts:
//   - Combinational lookup table / truth table
//   - Binary-to-seven-segment decoding

`timescale 1ns / 1ps

module seven_segment_decoder (
    input  wire [3:0] bin_in,
    output reg  [6:0] seg // Active-high: {a, b, c, d, e, f, g}
);

    always @(*) begin
        case (bin_in)
            4'h0: seg = 7'b1111110; // 0
            4'h1: seg = 7'b0110000; // 1
            4'h2: seg = 7'b1101101; // 2
            4'h3: seg = 7'b1111001; // 3
            4'h4: seg = 7'b0110011; // 4
            4'h5: seg = 7'b1011011; // 5
            4'h6: seg = 7'b1011111; // 6
            4'h7: seg = 7'b1110000; // 7
            4'h8: seg = 7'b1111111; // 8
            4'h9: seg = 7'b1111011; // 9
            4'hA: seg = 7'b1110111; // A
            4'hB: seg = 7'b0011111; // b
            4'hC: seg = 7'b1001110; // C
            4'hD: seg = 7'b0111101; // d
            4'hE: seg = 7'b1001111; // E
            4'hF: seg = 7'b1000111; // F
            default: seg = 7'b0000000;
        endcase
    end

endmodule
