/*
 * Copyright (c) 2026 Ezra Wolf
 * SPDX-License-Identifier: Apache-2.0
 *
 * TinyMOA top level for TinyTapeout IHP0P4 experimental tapeout.
 * 4x4 grid of 8x8 DCIM cores = 32x32 array.
 *
 * Pin mapping:
 *   ui_in[7:0]   data_in (weights or activations)
 *   uo_out[7:0]  result (column sum of four row-cores)
 *
 *   uio[0]       IN   wen
 *   uio[1]       IN   execute
 *   uio[2]       IN   read_next
 *   uio[3]       IN   acc_clear
 *   uio[4]       OUT  col_sel[0]
 *   uio[5]       OUT  col_sel[1]
 *   uio[6]       OUT  col_sel[2]
 *   uio[7]       OUT  done
 *   uio_oe       8'b11110000
 *
 * Data ordering (FPGA sends):
 *   Weight load: for each row (0-31), send 4 bytes (one per core column)
 *     row0_c0, row0_c1, row0_c2, row0_c3, row1_c0, row1_c1, ...
 *     (128 wen pulses total)
 *     wen_cnt[1:0] = core column, wen_cnt[4:2] = row within core,
 *     wen_cnt[6:5] = core row
 *   Execute: 4 pulses per bit-plane (one per core row)
 *     act_r0, act_r1, act_r2, act_r3
 *     exec_cnt[1:0] selects core row
 *   Readout: 32 read_next pulses
 *     columns 0-7 (core col 0), 8-15 (core col 1),
 *     16-23 (core col 2), 24-31 (core col 3)
 *     each result = sum of all 4 row-cores for that core column
 */

`default_nettype none
`timescale 1ns / 1ps

module tt_um_tinymoa_ihp0p4_32x32 (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    localparam DIM  = 8;
    localparam ACC  = 6;
    localparam GRID = 4;

    // Weight load counter: 128 pulses total
    // [1:0] = core column, [4:2] = row within core, [6:5] = core row
    reg [6:0] wen_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            wen_cnt <= 0;
        else if (uio_in[0])
            wen_cnt <= wen_cnt + 1;
    end

    wire [1:0] wen_core_col = wen_cnt[1:0];
    wire [1:0] wen_core_row = wen_cnt[6:5];

    // Execute counter: cycles through 4 core rows per bit-plane
    reg [1:0] exec_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            exec_cnt <= 0;
        else if (uio_in[3])
            exec_cnt <= 0;
        else if (uio_in[1])
            exec_cnt <= exec_cnt + 1;
    end

    // Readout counter: 32 columns
    // [4:3] = core column, [2:0] = column within core
    reg [4:0] read_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            read_cnt <= 0;
        else if (uio_in[3])
            read_cnt <= 0;
        else if (uio_in[2])
            read_cnt <= read_cnt + 1;
    end

    wire [1:0] read_core_col = read_cnt[4:3];
    wire [2:0] read_col_sel  = read_cnt[2:0];

    // Per-core signals
    wire [ACC-1:0] result [0:GRID-1][0:GRID-1]; // result[row][col]
    wire           done   [0:GRID-1][0:GRID-1];

    // 4x4 Core instantiation
    genvar r, c;
    generate
        for (r = 0; r < GRID; r = r + 1) begin : gen_row
            for (c = 0; c < GRID; c = c + 1) begin : gen_col

                wire core_wen  = uio_in[0] & (wen_core_col == c[1:0]) & (wen_core_row == r[1:0]);
                wire core_exec = uio_in[1] & (exec_cnt == r[1:0]);
                wire core_acc_clear = uio_in[3];

                tinymoa_dcim #(.ARRAY_DIM(DIM), .ACC_WIDTH(ACC)) u_dcim (
                    .clk       (clk),
                    .nrst      (rst_n),
                    .data_in   (ui_in),
                    .wen       (core_wen),
                    .execute   (core_exec),
                    .acc_clear (core_acc_clear),
                    .col_sel   (read_col_sel),
                    .result    (result[r][c]),
                    .dbg_done  (done[r][c])
                );
            end
        end
    endgenerate

    // Result: sum of all 4 row-cores for the selected core column
    wire [ACC:0]   sum01   = {1'b0, result[0][read_core_col]} + {1'b0, result[1][read_core_col]};
    wire [ACC:0]   sum23   = {1'b0, result[2][read_core_col]} + {1'b0, result[3][read_core_col]};
    wire [ACC+1:0] col_sum = {1'b0, sum01} + {1'b0, sum23};

    assign uo_out  = col_sum[7:0];
    wire any_done = done[0][0] | done[0][1] | done[0][2] | done[0][3]
                  | done[1][0] | done[1][1] | done[1][2] | done[1][3]
                  | done[2][0] | done[2][1] | done[2][2] | done[2][3]
                  | done[3][0] | done[3][1] | done[3][2] | done[3][3];
    assign uio_out = {any_done, read_col_sel, 4'b0};
    assign uio_oe  = 8'b11110000;

    wire _unused = ena;

endmodule
