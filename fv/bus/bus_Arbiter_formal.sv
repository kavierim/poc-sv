// SPDX-FileCopyrightText: 2026 Kari Vierimaa, Kempele, Finland
// SPDX-License-Identifier: Apache-2.0
//
// SymbiYosys formal wrapper for round-robin bus_Arbiter (PORTS = 4, OUTPUT_REG = 0).

`timescale 1ns/1ps

module bus_Arbiter_formal #(
  parameter int PORTS = 4
) (
  input logic             Clock,
  input logic             Reset,
  input logic             Arbitrate,
  input logic [PORTS-1:0] RequestVector
);

  logic             Arbitrated;
  logic [PORTS-1:0] GrantVector;
  logic [1:0]       GrantIndex;

  bus_Arbiter #(
    .STRATEGY("RR"),
    .PORTS(PORTS),
    .OUTPUT_REG(1'b0)
  ) dut (
    .Clock(Clock),
    .Reset(Reset),
    .Arbitrate(Arbitrate),
    .RequestVector(RequestVector),
    .Arbitrated(Arbitrated),
    .GrantVector(GrantVector),
    .GrantIndex(GrantIndex)
  );

  function automatic logic is_onehot0(input logic [PORTS-1:0] v);
    return (v & (v - 1'b1)) == '0;
  endfunction

  logic past_valid = 1'b0;

  always_comb begin
    if (!past_valid)
      assume(Reset);
    else
      assume(!Reset);
  end

  always_ff @(posedge Clock) begin
    past_valid <= 1'b1;

    if (past_valid && !Reset) begin
      // Mutual exclusion: GrantVector is always zero or one-hot.
      assert(is_onehot0(GrantVector));
      // Arbitrated matches Arbitrate directly in combinational mode.
      assert(Arbitrated == Arbitrate);
      // No grant when no request is asserted.
      if (RequestVector == '0)
        assert(GrantVector == '0);
      // When any request is asserted, grant selects an active requester and matching index.
      if (RequestVector != '0) begin
        assert(GrantVector != '0);
        assert((GrantVector & ~RequestVector) == '0);
        assert(GrantVector[GrantIndex]);
      end

      // Reachability covers: wrap-around arbitration across ports.
      cover(Arbitrate && RequestVector == 4'b1111 && GrantVector == 4'b0001);
      cover(Arbitrate && RequestVector == 4'b1111 && GrantVector == 4'b0010);
      cover(Arbitrate && RequestVector == 4'b1111 && GrantVector == 4'b1000);
    end
  end

endmodule
