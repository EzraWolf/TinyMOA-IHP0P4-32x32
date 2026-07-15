`default_nettype none
`timescale 1ns / 1ps

// `define USE_SA

module tt_um_tinymoa_ihp0p4_32x32 (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       ena,

    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe
);
    localparam CORE_N = 4;
    localparam DCIM_N = 8;
    localparam SA_N = 8;
    localparam WIDTH = 8;
`ifdef USE_SA
    localparam WIDTH_RESULT = $clog2(SA_N * ((1 << WIDTH) - 1) * ((1 << WIDTH) - 1) + 1);
`else
    localparam WIDTH_RESULT = $clog2(DCIM_N * WIDTH + 1);
`endif

    reg [9:0] wr_ct;
    reg [4:0] exec_ct;
    reg [6:0] rd_ct;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ct <= 0;
            exec_ct <= 0;
            rd_ct <= 0;
        end else begin
            if (uio_in[0])
                wr_ct <= wr_ct + 1'b1;

            if (uio_in[3]) begin
                exec_ct <= 0;
                rd_ct <= 0;
            end else begin
                if (uio_in[1])
                    exec_ct <= exec_ct + 1'b1;
                if (uio_in[2])
                    rd_ct <= rd_ct + 1'b1;
            end
        end
    end

    wire [1:0] write_core_col = wr_ct[4:3];
    wire [1:0] write_core_row = wr_ct[9:8];
    wire [1:0] execute_core_row = exec_ct[4:3];
`ifdef USE_SA
    wire [4:0] read_column = rd_ct / 3;
    wire [1:0] read_byte = rd_ct % 3;
`else
    wire [4:0] read_column = rd_ct[5:1];
    wire [1:0] read_byte = rd_ct[0];
`endif
    wire [1:0] read_core_col = read_column[4:3];
    wire [2:0] read_col_sel = read_column[2:0];

    wire [WIDTH_RESULT-1:0] core_result [0:CORE_N-1][0:CORE_N-1];
    wire core_done [0:CORE_N-1][0:CORE_N-1];

    genvar row;
    genvar col;
    generate
        for (row = 0; row < CORE_N; row = row + 1) begin : gen_row
            for (col = 0; col < CORE_N; col = col + 1) begin : gen_col
                wire core_wen = uio_in[0]
                    && write_core_row == row
                    && write_core_col == col;
                wire core_execute = uio_in[1] && execute_core_row == row;

`ifdef USE_SA
                tinymoa_sa #(
                    .SA_N         (SA_N),
                    .WIDTH        (WIDTH),
                    .WIDTH_RESULT (WIDTH_RESULT)
                ) core (
`else
                tinymoa_dcim #(
                    .DCIM_N       (DCIM_N),
                    .WIDTH        (WIDTH),
                    .WIDTH_RESULT (WIDTH_RESULT)
                ) core (
`endif
                    .i_clk       (clk),
                    .i_nrst      (rst_n),
                    .i_data      (ui_in),
                    .i_wen       (core_wen),
                    .i_execute   (core_execute),
                    .i_acc_clear (uio_in[3]),
                    .i_col_sel   (read_col_sel),
                    .o_result    (core_result[row][col]),
                    .o_done      (core_done[row][col])
                );
            end
        end
    endgenerate

    wire [WIDTH_RESULT:0] sum_01 =
        core_result[0][read_core_col] + core_result[1][read_core_col];
    wire [WIDTH_RESULT:0] sum_23 =
        core_result[2][read_core_col] + core_result[3][read_core_col];
    wire [WIDTH_RESULT+1:0] column_sum = sum_01 + sum_23;

    wire [23:0] padded_sum = column_sum;
    assign uo_out = read_byte == 0 ? padded_sum[7:0]
                  : read_byte == 1 ? padded_sum[15:8]
                  : padded_sum[23:16];

    wire any_done = core_done[0][0] | core_done[0][1] | core_done[0][2] | core_done[0][3]
                  | core_done[1][0] | core_done[1][1] | core_done[1][2] | core_done[1][3]
                  | core_done[2][0] | core_done[2][1] | core_done[2][2] | core_done[2][3]
                  | core_done[3][0] | core_done[3][1] | core_done[3][2] | core_done[3][3];

    assign uio_out = {any_done, read_col_sel, 4'b0};
    assign uio_oe = 8'b11110000;

    wire _unused = ena;
endmodule
