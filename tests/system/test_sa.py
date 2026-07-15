# SPDX-License-Identifier: Apache-2.0

import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, Timer

SA_N = 32


async def setup(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.ena.value = 1
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 2)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)


async def load_weights(dut, weights):
    for row in weights:
        for weight in row:
            dut.ui_in.value = weight
            dut.uio_in.value = 0b0001
            await ClockCycles(dut.clk, 1)
    dut.uio_in.value = 0


async def execute(dut, activation):
    for value in activation:
        dut.ui_in.value = value
        dut.uio_in.value = 0b0010
        await ClockCycles(dut.clk, 1)
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 1)


async def read_results(dut):
    values = []
    for _ in range(SA_N):
        value = 0
        for byte in range(3):
            value |= int(dut.uo_out.value) << (8 * byte)
            dut.uio_in.value = 0b0100
            await ClockCycles(dut.clk, 1)
            await Timer(1, unit="ns")
        values.append(value)
    dut.uio_in.value = 0
    return values


@cocotb.test()
async def test_8b_32x32(dut):
    await setup(dut)
    rng = random.Random(123)
    weights = [[rng.randrange(256) for _ in range(SA_N)] for _ in range(SA_N)]
    activation = [rng.randrange(256) for _ in range(SA_N)]
    expected = [
        sum(weights[row][col] * activation[row] for row in range(SA_N))
        for col in range(SA_N)
    ]
    await load_weights(dut, weights)
    await execute(dut, activation)
    assert await read_results(dut) == expected
