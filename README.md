\# 7-Bit I2C Master-Slave Controller \& Layered SystemVerilog Verification



RTL design and layered OOP verification environment for a 7-bit addressed I2C Master-Slave system in Xilinx Vivado (`xsim`).



\## Repository Structure

\- `rtl/i2c\_controller.sv` — Synthesizable `i2c\_master`, behavioral `i2c\_slave` (`7'h50`), and `i2c\_system\_top` with open-drain `inout` lines and `pullup` primitives.

\- `tb/testbench.sv` — Self-checking SystemVerilog verification environment (`transaction`, `generator`, `driver`, `monitor`, `scoreboard`, `environment`, `program test`, and `tb\_i2c\_top`).



\## How to Run in Vivado

1\. Add `rtl/i2c\_controller.sv` under \*\*Design Sources\*\* (`i2c\_system\_top` as Design Top).

2\. Add `tb/testbench.sv` under \*\*Simulation Sources (`sim\_1`)\*\* (`tb\_i2c\_top` as Simulation Top).

3\. Click \*\*Run Behavioral Simulation\*\* and press \*\*F3 (Run All)\*\* to execute all 30 randomized write, read, and invalid-address NACK transactions.

