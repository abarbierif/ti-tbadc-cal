import cocotb
from cocotb.triggers import Timer
from cocotb.clock import Clock
import numpy as np

CLOCK_FREQUENCY = 50e+06                    # 50 MHz
CLOCK_PERIOD    = (1/CLOCK_FREQUENCY)*1e+09 # 20 ns
NUM_ADC         = 8

# clock generator
#async def clock_generator(clock_wire):
#    while True:
#        clock_wire.value = 0
#        await Timer((CLOCK_PERIOD/2), unit="ns")
#        clock_wire.value = 1
#        await Timer((CLOCK_PERIOD/2), unit="ns")

@cocotb.test()
async def test_frame_buffer(dut):
    # two clock options
    #cocotb.start_soon(clock_generator(dut.clk))
    Clock(dut.clk, CLOCK_PERIOD, unit="ns").start()

    dut.rst.value = 1
    dut.write.value = 0
    dut.ivalid.value = 0
    dut.iready.value = 0
    dut.data_in.value = 0
    await Timer((5*CLOCK_PERIOD)-1, unit="ns")
    dut.rst.value = 0
    await Timer((50*CLOCK_PERIOD), unit="ns")
    await Timer((1*CLOCK_PERIOD/2), unit="ns")
    dut.data_in.value = np.random.randint(0,255)
    dut.ivalid.value = 1
    for adc in range(3*NUM_ADC):
        await Timer((1*CLOCK_PERIOD), unit="ns")
        dut.write.value = 1
        await Timer((1*CLOCK_PERIOD), unit="ns")
        dut.write.value = 0
        dut.data_in.value = np.random.randint(0,255)
        dut.ivalid.value = np.random.randint(0,2)
    await Timer((50*CLOCK_PERIOD), unit="ns")
    dut.iready.value = 1
    await Timer((50*CLOCK_PERIOD), unit="ns")
