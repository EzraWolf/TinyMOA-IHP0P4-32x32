# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import Timer


def dcim_s(value):
    bits = [(value >> bit) & 1 for bit in range(8)]
    return (
        (bits[0] & bits[1])
        + (bits[2] | bits[3])
        + (bits[4] & bits[5])
        + (bits[6] | bits[7])
    )


async def check(dut, value):
    dut.i_data.value = value
    await Timer(1, unit="ns")
    assert int(dut.o_data.value) == dcim_s(value)


@cocotb.test()
async def test_all_zero(dut):
    await check(dut, 0x00)


@cocotb.test()
async def test_all_one(dut):
    await check(dut, 0xFF)


@cocotb.test()
async def test_alternating_low(dut):
    await check(dut, 0x55)


@cocotb.test()
async def test_alternating_high(dut):
    await check(dut, 0xAA)


@cocotb.test()
async def test_low_bit(dut):
    await check(dut, 0x01)


@cocotb.test()
async def test_high_bit(dut):
    await check(dut, 0x80)
