`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12.12.2026 00:08:58
// Design Name: 
// Module Name: testbench
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


`include "interface11.sv"
`include "transaction.sv"
`include "generator.sv"
`include "driver.sv"
`include "monitor.sv"
`include "scoreboard.sv"
`include "environment.sv"
`include "test.sv"

module tb_i2c_top;
  logic clk = 0;
  always #5 clk = ~clk; // 100 MHz system clock

  i2c_intf intf(clk);
  test     t1(intf);

  i2c_system_top dut (
    .clk       (clk),
    .rst       (intf.rst),
    .start     (intf.start),
    .rw        (intf.rw),
    .addr      (intf.addr),
    .data_in   (intf.data_in),
    .data_out  (intf.data_out),
    .slave_mem (intf.slave_mem),
    .busy      (intf.busy),
    .done      (intf.done),
    .ack_error (intf.ack_error),
    .sda_mon   (intf.sda_mon),
    .scl_mon   (intf.scl_mon)
  );

  initial begin
    intf.rst = 1;
    #25 intf.rst = 0;
  end
endmodule