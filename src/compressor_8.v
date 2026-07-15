/*
 * Copyright (c) 2026 Ezra Wolf
 * SPDX-License-Identifier: Apache-2.0
 *
 * TinyMOA 8-input popcount compressor
 *
 * Three modes selected via `define at elaboration:
 *
 *   SINGLE_APPROX_COMPRESSOR (DCIM-S):
 *     1 AND/OR approx level + exact popcount of 4. Range 0-4.
 *     ~40% fewer transistors, ~4.03% RMSE.
 *
 *   DOUBLE_APPROX_COMPRESSOR (DCIM-D):
 *     2 AND/OR approx levels + exact popcount of 2. Range 0-2.
 *     ~55% fewer transistors, ~6.76% RMSE.
 *
 *   Default / DCIM-E (Exact):
 *     Full 8:4 popcount. Zero RMSE.
 *
 * AND underestimates (1+1 -> 1), OR overestimates (0+1 -> 1).
 * Alternating AND/OR pairs partially cancel these errors.
 *
 * Reference: ISSCC 2022, Wang et al.
 * "DIMC: 2219TOPS/W 2569F2/b Digital In-Memory Computing Macro
 *  in 28nm Based on Approximate Arithmetic Hardware"
 */

`default_nettype none
`timescale 1ns / 1ps

module tinymoa_compressor_8 (
    input  [7:0] i_data,
    output [3:0] o_data
);

`ifdef SINGLE_APPROX_COMPRESSOR // DCIM-S

    // Level 1 (approx): 4 AND/OR pairs
    // AND underestimates. OR overestimates
    // Errors partially cancel out by alternating pairs
    wire l1_0 = i_data[0] & i_data[1];
    wire l1_1 = i_data[2] | i_data[3];
    wire l1_2 = i_data[4] & i_data[5];
    wire l1_3 = i_data[6] | i_data[7];

    // Level 2 (exact): popcount of 4 -> range 0-4
    assign o_data = (4'd0 + l1_0) + l1_1 + l1_2 + l1_3;

`elsif DOUBLE_APPROX_COMPRESSOR // DCIM-D

    // Level 1 (approx): 4 AND/OR pairs
    wire l1_0 = i_data[0] & i_data[1];
    wire l1_1 = i_data[2] | i_data[3];
    wire l1_2 = i_data[4] & i_data[5];
    wire l1_3 = i_data[6] | i_data[7];

    // Level 2 (approx): 2 AND/OR pairs
    wire l2_0 = l1_0 & l1_1;
    wire l2_1 = l1_2 | l1_3;

    // Level 3 (exact): popcount of 2 -> range 0-2
    assign o_data = {2'b0, (2'd0 + l2_0) + l2_1};

`else // DCIM-E (exact)

    // Full 8:4 popcount; 4'd0 widens the chain to prevent truncation
    assign o_data = (4'd0 + i_data[0]) + i_data[1] + i_data[2] + i_data[3]
                       + i_data[4] + i_data[5] + i_data[6] + i_data[7];
`endif

endmodule
