# SPDX-License-Identifier: Apache-2.0

import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, Timer

DCIM_N = 8
CORE_N = 4
ARRAY_N = DCIM_N * CORE_N
WORD_WIDTH = 8


def dcim_s_popcount(bits):
    return (
        (bits[0] & bits[1])
        + (bits[2] | bits[3])
        + (bits[4] & bits[5])
        + (bits[6] | bits[7])
    )


def dcim_s_mvm(weights, activation):
    results = []
    for col in range(ARRAY_N):
        total = 0
        for core_row in range(CORE_N):
            base = core_row * DCIM_N
            for bit in range(WORD_WIDTH):
                xnor = [
                    1
                    - (
                        ((weights[base + row][col] >> bit) & 1)
                        ^ ((activation[base + row] >> bit) & 1)
                    )
                    for row in range(DCIM_N)
                ]
                total += dcim_s_popcount(xnor)
        results.append(total)
    return results


async def setup(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.ena.value = 1
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 1)
    dut.rst_n.value = 1


async def load_weights(dut, weights):
    for row in weights:
        for weight in row:
            dut.ui_in.value = weight
            dut.uio_in.value = 0b0001
            await ClockCycles(dut.clk, 1)
    dut.ui_in.value = 0
    dut.uio_in.value = 0


async def execute(dut, activation):
    for word in activation:
        dut.ui_in.value = word
        dut.uio_in.value = 0b0010
        await ClockCycles(dut.clk, 1)
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 1)


async def read_results(dut):
    results = []
    for _ in range(ARRAY_N):
        low = int(dut.uo_out.value)
        dut.uio_in.value = 0b0100
        await ClockCycles(dut.clk, 1)
        await Timer(1, unit="ns")
        high = int(dut.uo_out.value)
        results.append(low | (high << 8))
        dut.uio_in.value = 0b0100
        await ClockCycles(dut.clk, 1)
        await Timer(1, unit="ns")
    dut.uio_in.value = 0
    return results


@cocotb.test()
async def test_8b_32x32_random(dut):
    await setup(dut)
    rng = random.Random(99)
    weights = [[rng.randrange(256) for _ in range(ARRAY_N)] for _ in range(ARRAY_N)]
    activation = [rng.randrange(256) for _ in range(ARRAY_N)]
    await load_weights(dut, weights)
    await execute(dut, activation)
    assert await read_results(dut) == dcim_s_mvm(weights, activation)


@cocotb.test()
async def test_8b_max_result(dut):
    await setup(dut)
    weights = [[0xFF] * ARRAY_N for _ in range(ARRAY_N)]
    activation = [0xFF] * ARRAY_N
    await load_weights(dut, weights)
    await execute(dut, activation)
    assert await read_results(dut) == dcim_s_mvm(weights, activation)
