`default_nettype none
`timescale 1ns / 1ps

module tinymoa_sa #(
    parameter SA_N = 8,
    parameter WIDTH = 8,
    parameter WIDTH_RESULT = $clog2(SA_N * ((1 << WIDTH) - 1) * ((1 << WIDTH) - 1) + 1)
)(
    input  wire                    i_clk,
    input  wire                    i_nrst,
    input  wire [WIDTH-1:0]        i_data,
    input  wire                    i_wen,
    input  wire                    i_execute,
    input  wire                    i_acc_clear,
    input  wire [$clog2(SA_N)-1:0] i_col_sel,
    output wire [WIDTH_RESULT-1:0] o_result,
    output reg                     o_done
);
    reg [WIDTH-1:0] weights [0:SA_N-1][0:SA_N-1];
    reg [WIDTH-1:0] activations [0:SA_N-1];
    reg [WIDTH_RESULT-1:0] results [0:SA_N-1];
    reg [$clog2(SA_N)-1:0] write_row;
    reg [$clog2(SA_N)-1:0] write_col;
    reg [$clog2(SA_N)-1:0] activation_row;

    wire [WIDTH-1:0] activation_word [0:SA_N-1];
    wire [2*WIDTH-1:0] product [0:SA_N-1][0:SA_N-1];
    wire [WIDTH_RESULT-1:0] sum [0:SA_N-1][0:SA_N];

    genvar row;
    genvar col;
    generate
        for (row = 0; row < SA_N; row = row + 1) begin : gen_row
            assign activation_word[row] =
                (i_execute && activation_row == row) ? i_data : activations[row];
            for (col = 0; col < SA_N; col = col + 1)
                assign product[row][col] = weights[row][col] * activation_word[row];
        end

        for (col = 0; col < SA_N; col = col + 1) begin : gen_col
            assign sum[col][0] = 0;
            for (row = 0; row < SA_N; row = row + 1)
                assign sum[col][row + 1] = sum[col][row] + product[row][col];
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
            for (i = 0; i < SA_N; i = i + 1) begin
                activations[i] <= 0;
                results[i] <= 0;
                for (j = 0; j < SA_N; j = j + 1)
                    weights[i][j] <= 0;
            end
        end else begin
            o_done <= 0;

            if (i_wen) begin
                weights[write_row][write_col] <= i_data;
                if (write_col == SA_N - 1) begin
                    write_col <= 0;
                    write_row <= write_row + 1'b1;
                end else begin
                    write_col <= write_col + 1'b1;
                end
            end

            if (i_acc_clear) begin
                activation_row <= 0;
                for (i = 0; i < SA_N; i = i + 1)
                    results[i] <= 0;
            end else if (i_execute) begin
                activations[activation_row] <= i_data;
                if (activation_row == SA_N - 1) begin
                    activation_row <= 0;
                    for (i = 0; i < SA_N; i = i + 1)
                        results[i] <= sum[i][SA_N];
                    o_done <= 1;
                end else begin
                    activation_row <= activation_row + 1'b1;
                end
            end
        end
    end
endmodule
