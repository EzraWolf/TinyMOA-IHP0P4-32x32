from pathlib import Path

import pytest
from cocotb_test import simulator

ROOT = Path(__file__).parent.resolve()
SRC = ROOT.parent / "src"
BUILD = ROOT / "sim_build"


def test_compressor_unit():
    simulator.run(
        verilog_sources=[
            str(SRC / "compressor_8.v"),
            str(ROOT / "unit" / "tb_compressor.v"),
        ],
        toplevel="tb_compressor",
        module="unit.test_compressor",
        simulator="icarus",
        defines=["SINGLE_APPROX_COMPRESSOR"],
        sim_build=str(BUILD / "compressor"),
        python_search=[str(ROOT)],
    )


def test_dcim_system():
    simulator.run(
        verilog_sources=[
            str(SRC / "project.v"),
            str(SRC / "dcim.v"),
            str(SRC / "compressor_8.v"),
            str(ROOT / "system" / "tb_dcim.v"),
        ],
        toplevel="tb_system",
        module="system.test_dcim",
        simulator="icarus",
        defines=["SINGLE_APPROX_COMPRESSOR"],
        sim_build=str(BUILD / "dcim"),
        python_search=[str(ROOT)],
    )


def test_sa_system():
    simulator.run(
        verilog_sources=[
            str(SRC / "project.v"),
            str(SRC / "sa.v"),
            str(ROOT / "system" / "tb_dcim.v"),
        ],
        toplevel="tb_system",
        module="system.test_sa",
        simulator="icarus",
        defines=["USE_SA"],
        sim_build=str(BUILD / "sa"),
        python_search=[str(ROOT)],
    )


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
