`default_nettype none
`timescale 1ns / 1ps

module tb_compressor (
    input  wire [7:0] i_data,
    output wire [3:0] o_data
);
    tinymoa_compressor_8 dut (
        .i_data (i_data),
        .o_data (o_data)
    );
endmodule
