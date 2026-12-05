// Module: vending_fsm.v
// Description:
//   8-state synchronous Finite State Machine (FSM) controlling the digital
//   vending machine datapath. Implements explicit state encoding, synchronous
//   state transitions, combinational next-state logic, and datapath control
//   outputs.
//
// States:
//   IDLE     (3'b000) - Waiting for transaction start
//   SELECT   (3'b001) - Product selection / adjustment
//   PAYMENT  (3'b010) - Accepting virtual coins
//   VERIFY   (3'b011) - Checking comparator (sufficient vs insufficient)
//   DISPENSE (3'b100) - Authorizing product dispense and change capture
//   CHANGE   (3'b101) - Clearing balance after change calculation
//   REFUND   (3'b110) - Latching refund amount and clearing balance
//   COMPLETE (3'b111) - Signaling transaction completion, then returning IDLE
//
// Digital Logic Concepts:
//   - Finite State Machine (FSM) with 3-bit state flip-flops
//   - Combinational next-state and output decoding
//   - Synchronous active-high reset

`timescale 1ns / 1ps

module vending_fsm (
    input  wire       clk,
    input  wire       rst,
    input  wire       select_btn,
    input  wire       coin_insert,
    input  wire       buy_btn,
    input  wire       cancel_btn,
    input  wire       sufficient_funds,
    input  wire       insufficient_funds,
    output reg  [2:0] state,
    output reg        accept_coins,
    output reg        allow_select,
    output reg        clear_balance,
    output reg        clear_tx_outputs,
    output reg        dispense,
    output reg        calc_change,
    output reg        refund_en,
    output reg        insufficient_err,
    output reg        tx_complete,
    output reg        tx_success,
    output reg        tx_cancelled
);

    // 3-Bit Binary State Encoding
    localparam [2:0]
        STATE_IDLE     = 3'b000,
        STATE_SELECT   = 3'b001,
        STATE_PAYMENT  = 3'b010,
        STATE_VERIFY   = 3'b011,
        STATE_DISPENSE = 3'b100,
        STATE_CHANGE   = 3'b101,
        STATE_REFUND   = 3'b110,
        STATE_COMPLETE = 3'b111;

    reg [2:0] next_state;
    reg       last_tx_was_cancel;

    // 1. Sequential State Register & Status Flip-Flops
    always @(posedge clk) begin
        if (rst) begin
            state              <= STATE_IDLE;
            insufficient_err   <= 1'b0;
            last_tx_was_cancel <= 1'b0;
        end else begin
            state <= next_state;

            // Latch a clean 1-cycle insufficient-funds pulse on VERIFY -> PAYMENT
            if ((state == STATE_VERIFY) && insufficient_funds) begin
                insufficient_err <= 1'b1;
            end else begin
                insufficient_err <= 1'b0;
            end

            // Remember whether COMPLETE was reached via purchase or cancellation
            if (state == STATE_DISPENSE) begin
                last_tx_was_cancel <= 1'b0;
            end else if (state == STATE_REFUND) begin
                last_tx_was_cancel <= 1'b1;
            end else if (state == STATE_IDLE && (select_btn || coin_insert || buy_btn)) begin
                last_tx_was_cancel <= 1'b0;
            end
        end
    end

    // 2. Combinational Next-State Logic
    always @(*) begin
        next_state = state;

        case (state)
            STATE_IDLE: begin
                if (cancel_btn) begin
                    next_state = STATE_IDLE;
                end else if (coin_insert) begin
                    next_state = STATE_PAYMENT;
                end else if (select_btn) begin
                    next_state = STATE_SELECT;
                end else if (buy_btn) begin
                    next_state = STATE_VERIFY;
                end
            end

            STATE_SELECT: begin
                if (cancel_btn) begin
                    next_state = STATE_REFUND;
                end else if (coin_insert) begin
                    next_state = STATE_PAYMENT;
                end else if (buy_btn) begin
                    next_state = STATE_VERIFY;
                end else begin
                    next_state = STATE_SELECT;
                end
            end

            STATE_PAYMENT: begin
                if (cancel_btn) begin
                    next_state = STATE_REFUND;
                end else if (buy_btn) begin
                    next_state = STATE_VERIFY;
                end else begin
                    next_state = STATE_PAYMENT;
                end
            end

            STATE_VERIFY: begin
                if (sufficient_funds) begin
                    next_state = STATE_DISPENSE;
                end else begin
                    next_state = STATE_PAYMENT;
                end
            end

            STATE_DISPENSE: begin
                next_state = STATE_CHANGE;
            end

            STATE_CHANGE: begin
                next_state = STATE_COMPLETE;
            end

            STATE_REFUND: begin
                next_state = STATE_COMPLETE;
            end

            STATE_COMPLETE: begin
                next_state = STATE_IDLE;
            end

            default: begin
                next_state = STATE_IDLE;
            end
        endcase
    end

    // 3. Combinational Output Control Logic
    always @(*) begin
        accept_coins     = 1'b0;
        allow_select     = 1'b0;
        clear_balance    = 1'b0;
        clear_tx_outputs = 1'b0;
        dispense         = 1'b0;
        calc_change      = 1'b0;
        refund_en        = 1'b0;
        tx_complete      = 1'b0;
        tx_success       = 1'b0;
        tx_cancelled     = 1'b0;

        case (state)
            STATE_IDLE: begin
                accept_coins     = !cancel_btn;
                allow_select     = 1'b1;
                clear_tx_outputs = (select_btn || coin_insert || buy_btn || cancel_btn);
            end

            STATE_SELECT: begin
                accept_coins = !cancel_btn;
                allow_select = 1'b1;
            end

            STATE_PAYMENT: begin
                accept_coins = !cancel_btn;
                allow_select = 1'b1;
            end

            STATE_VERIFY: begin
                
            end

            STATE_DISPENSE: begin
                dispense    = 1'b1;
                calc_change = 1'b1; 
            end

            STATE_CHANGE: begin
                clear_balance = 1'b1; 
            end

            STATE_REFUND: begin
                refund_en     = 1'b1; 
                clear_balance = 1'b1; 
            end

            STATE_COMPLETE: begin
                tx_complete  = 1'b1;
                tx_success   = !last_tx_was_cancel;
                tx_cancelled = last_tx_was_cancel;
            end

            default: begin
                clear_balance = 1'b1;
            end
        endcase
    end

endmodule
