// SPDX-FileCopyrightText: 2026 Kari Vierimaa, Kempele, Finland
// SPDX-License-Identifier: Apache-2.0
//
// SymbiYosys formal wrapper for fifo_Stage (STAGES = 1, DATA_BITS = 8).
// Proves post-reset idle, valid/data stability under backpressure, and exact
// beat ordering using a 2-slot reference model.

`timescale 1ns/1ps

module fifo_Stage_formal #(
  parameter int DATA_BITS = 8
) (
  input logic                 Clock,
  input logic                 Reset,
  input logic                 Put,
  input logic [DATA_BITS-1:0] DataIn,
  input logic                 Got
);

  logic                 Full;
  logic                 Valid;
  logic [DATA_BITS-1:0] DataOut;

  fifo_Stage #(
    .DATA_BITS(DATA_BITS),
    .STAGES(1),
    .LIGHT_WEIGHT(1'b0)
  ) dut (
    .Clock(Clock),
    .Reset(Reset),
    .Put(Put),
    .DataIn(DataIn),
    .Full(Full),
    .Valid(Valid),
    .DataOut(DataOut),
    .Got(Got)
  );

  // Environment assumptions: clean reset, no write while full, no read while empty.
  logic past_valid = 1'b0;
  logic past_rst   = 1'b1;
  logic past_valid_o = 1'b0;
  logic past_got     = 1'b0;
  logic [DATA_BITS-1:0] past_data_o = '0;

  // 2-slot exact reference queue matching the single full stage (A + B registers).
  logic [DATA_BITS-1:0] ref_q [0:1];
  logic [1:0]           ref_cnt = 2'd0;

  always_comb begin
    if (!past_valid)
      assume(Reset);
    if (Reset) begin
      assume(!Put);
      assume(!Got);
    end else begin
      if (Full)
        assume(!Put);
      if (!Valid)
        assume(!Got);
    end
  end

  always_ff @(posedge Clock) begin
    past_valid   <= 1'b1;
    past_rst     <= Reset;
    past_valid_o <= Valid;
    past_got     <= Got;
    past_data_o  <= DataOut;

    if (Reset) begin
      ref_cnt <= 2'd0;
    end else begin
      case ({Put, Got})
        2'b10: begin
          ref_q[ref_cnt[0]] <= DataIn;
          ref_cnt           <= ref_cnt + 2'd1;
        end
        2'b01: begin
          ref_q[0] <= ref_q[1];
          ref_cnt  <= ref_cnt - 2'd1;
        end
        2'b11: begin
          if (ref_cnt == 2'd1) begin
            ref_q[0] <= DataIn;
          end else if (ref_cnt == 2'd2) begin
            ref_q[0] <= ref_q[1];
            ref_q[1] <= DataIn;
          end
        end
        default: ;
      endcase
    end

    if (past_valid) begin
      if (past_rst) begin
        assert(!Valid);
        assert(!Full);
      end
      // AXI/stream handshake stability: Valid and DataOut stay held until Got.
      if (!past_rst && !Reset && past_valid_o && !past_got) begin
        assert(Valid);
        assert(DataOut == past_data_o);
      end
      // Inductive invariants linking the 2-slot reference queue to the single full stage.
      assert(ref_cnt <= 2'd2);
      assert(Valid == (ref_cnt != 2'd0));
      assert(Full  == (ref_cnt == 2'd2));
      if (Valid)
        assert(DataOut == ref_q[0]);
      if (Full)
        assert(dut.gen_pipeline.gen_full_stage.genStage[0].A == ref_q[1]);

      cover(Full);
      cover(Valid && Got && Put);
      cover(past_valid && !past_rst && past_valid_o && past_got && !Valid);
    end
  end

endmodule
