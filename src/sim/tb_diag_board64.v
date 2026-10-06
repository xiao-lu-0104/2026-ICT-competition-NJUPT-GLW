`timescale 1ns/1ps
//minimal sim: expect a 'U' (0x55) pattern byte right after reset release,
//then inject 'A' (0x41) on the RX line and expect the echoed 0x41.
module tb_diag_board64;
  reg clk50 = 0;
  reg reset_n = 0;
  reg rx_line = 1;

  wire tx_line;
  wire led_lock;
  wire led_alive;

  integer i;

  diag_board64 dut (
    .clk50     (clk50),
    .reset_n   (reset_n),
    .uart_rxd  (rx_line),
    .uart_txd  (tx_line),
    .led_lock  (led_lock),
    .led_alive (led_alive)
  );

  always #10 clk50 = ~clk50;   // 20 ns -> 50 MHz

  localparam integer TBIT = 8681;   // 115200 baud, ns (8680.6 rounded)

  task inject(input [7:0] d);
    integer k;
    begin
      rx_line = 1'b0; #(TBIT);
      for (k=0;k<8;k=k+1) begin rx_line = d[k]; #(TBIT); end
      rx_line = 1'b1; #(TBIT);
    end
  endtask

  //continuous decoder of the TX line (sample bit0 at 1.5 bit periods)
  reg [7:0] b;
  initial begin : decoder
    forever begin
      @(negedge tx_line);
      #(TBIT*3/2);
      for (i=0;i<8;i=i+1) begin b[i] = tx_line; #(TBIT); end
      $display("t=%0t  RX byte = 0x%02x", $time, b);
    end
  end

  initial begin
    #200 reset_n = 1;
    #100000;
    $display("t=%0t  locked=%b  inject 'A'(0x41)", $time, led_lock);
    inject(8'h41);
    #200000;
    $display("t=%0t  final: locked=%b led_alive=%b", $time, led_lock, led_alive);
    $finish;
  end
endmodule
