// SPDX-FileCopyrightText: 2026 Kari Vierimaa, Kempele, Finland
// SPDX-License-Identifier: Apache-2.0
//
// SymbiYosys formal wrapper for sync_Reset (SYNC_DEPTH = 2).

`timescale 1ns/1ps

module sync_Reset_formal #(
  parameter int SYNC_DEPTH = 2
) (
  input logic Clock,
  input logic Input,
  input logic D
);

  logic Output;
  logic past_valid = 1'b0;
  int   low_cnt    = 0;

  sync_Reset #(
    .SYNC_DEPTH(SYNC_DEPTH)
  ) dut (
    .Clock(Clock),
    .Input(Input),
    .D(D),
    .Output(Output)
  );

  // Check synchronous deassertion with async Input held low after initial reset.
  always_comb begin
    if (!past_valid)
      assume(Input);
    else
      assume(!Input);
    assume(!D);
  end

  always_ff @(posedge Clock) begin
    past_valid <= 1'b1;
    if (Input) begin
      low_cnt <= 0;
    end else if (low_cnt < SYNC_DEPTH + 4) begin
      low_cnt <= low_cnt + 1;
    end

    if (past_valid) begin
      // Output remains asserted until SYNC_DEPTH+1 clock edges after deassertion.
      if (low_cnt < SYNC_DEPTH)
        assert(Output == 1'b1);
      if (low_cnt >= SYNC_DEPTH + 1)
        assert(Output == 1'b0);

      cover(low_cnt == 0 && Output == 1'b1);
      cover(low_cnt >= SYNC_DEPTH + 1 && Output == 1'b0);
    end
  end

endmodule
