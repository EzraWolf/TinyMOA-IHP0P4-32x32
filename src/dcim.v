`default_nettype none
`timescale 1ns / 1ps

module tinymoa_dcim #(
    parameter DCIM_N = 8,
    parameter WIDTH = 8,
    parameter WIDTH_RESULT = $clog2(DCIM_N * WIDTH + 1)
)(
    input  wire                          i_clk,
    input  wire                          i_nrst,
    input  wire [WIDTH-1:0]              i_data,
    input  wire                          i_wen,
    input  wire                          i_execute,
    input  wire                          i_acc_clear,
    input  wire [$clog2(DCIM_N)-1:0]     i_col_sel,
    output wire [WIDTH_RESULT-1:0]       o_result,
    output reg                           o_done
);
    reg [WIDTH-1:0] weights [0:DCIM_N-1][0:DCIM_N-1];
    reg [WIDTH-1:0] activations [0:DCIM_N-1];
    reg [WIDTH_RESULT-1:0] results [0:DCIM_N-1];
    reg [$clog2(DCIM_N)-1:0] write_row;
    reg [$clog2(DCIM_N)-1:0] write_col;
    reg [$clog2(DCIM_N)-1:0] activation_row;

    wire [WIDTH-1:0] activation_word [0:DCIM_N-1];
    wire [3:0] popcount [0:DCIM_N-1][0:WIDTH-1];
    wire [WIDTH_RESULT-1:0] bit_sum [0:DCIM_N-1][0:WIDTH];

    genvar row;
    generate
        for (row = 0; row < DCIM_N; row = row + 1) begin : gen_activation
            assign activation_word[row] =
                (i_execute && activation_row == row) ? i_data : activations[row];
        end
    endgenerate

    genvar col;
    genvar bit_index;
    genvar xnor_row;
    generate
        for (col = 0; col < DCIM_N; col = col + 1) begin : gen_col
            assign bit_sum[col][0] = {WIDTH_RESULT{1'b0}};
            for (bit_index = 0; bit_index < WIDTH; bit_index = bit_index + 1) begin : gen_bit
                wire [DCIM_N-1:0] xnor_data;
                for (xnor_row = 0; xnor_row < DCIM_N; xnor_row = xnor_row + 1) begin : gen_xnor
                    assign xnor_data[xnor_row] =
                        ~(weights[xnor_row][col][bit_index] ^ activation_word[xnor_row][bit_index]);
                end

                tinymoa_compressor_8 compressor (
                    .i_data (xnor_data),
                    .o_data (popcount[col][bit_index])
                );

                assign bit_sum[col][bit_index + 1] =
                    bit_sum[col][bit_index] + popcount[col][bit_index];
            end
        end
    endgenerate

    assign o_result = results[i_col_sel];

    integer i;
    integer j;
    always @(posedge i_clk or negedge i_nrst) begin
        if (!i_nrst) begin
            write_row <= 0;
            write_col <= 0;
            activation_row <= 0;
            o_done <= 0;
            for (i = 0; i < DCIM_N; i = i + 1) begin
                activations[i] <= 0;
                results[i] <= 0;
                for (j = 0; j < DCIM_N; j = j + 1)
                    weights[i][j] <= 0;
            end
        end else begin
            o_done <= 0;

            if (i_wen) begin
                weights[write_row][write_col] <= i_data;
                if (write_col == DCIM_N - 1) begin
                    write_col <= 0;
                    write_row <= write_row + 1'b1;
                end else begin
                    write_col <= write_col + 1'b1;
                end
            end

            if (i_acc_clear) begin
                activation_row <= 0;
                for (i = 0; i < DCIM_N; i = i + 1)
                    results[i] <= 0;
            end else if (i_execute) begin
                activations[activation_row] <= i_data;
                if (activation_row == DCIM_N - 1) begin
                    activation_row <= 0;
                    for (i = 0; i < DCIM_N; i = i + 1)
                        results[i] <= bit_sum[i][WIDTH];
                    o_done <= 1;
                end else begin
                    activation_row <= activation_row + 1'b1;
                end
            end
        end
    end
endmodule
