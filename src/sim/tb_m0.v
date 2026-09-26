`timescale 1ns/1ps

module tb_m0;

  reg clk;
  reg reset_n;

  initial clk = 0;
  always #10 clk = ~clk;

  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  wire [31:0]haddr;
  wire [1:0]htrans;
  wire [2:0]hsize;
  wire hwrite;
  wire [31:0]hwdata;

  wire [31:0]hrdata;
  wire hready;
  wire hresp;
  wire lockup;

  reg [31:0]mon_addr;
  reg mon_we;
  reg [7:0]ch;

  m0_wrap m0_wrap_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .haddr (haddr),
    .htrans(htrans),
    .hsize (hsize),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hrdata(hrdata),
    .hready(hready),
    .hresp(hresp),
    .lockup(lockup)
  );

  ahb_ram ahb_ram_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .haddr(haddr),
    .htrans(htrans),
    .hsize(hsize),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hrdata(hrdata),
    .hready(hready),
    .hresp (hresp)
  );

always @(posedge clk) begin
  mon_addr <= haddr;
  mon_we   <= hready & htrans[1] & hwrite;
end

always @(posedge clk) begin
  if (mon_we && (mon_addr[31:12] == 20'h00002)) begin      
    ch = hwdata[8*mon_addr[1:0] +: 8];                     
    if (ch == 8'h00) begin $display(""); $finish; end      
    else $write("%c", ch);
  end
end

integer i;
initial begin
  for (i = 0; i < 16384; i = i + 1) ahb_ram_inst0.mem[i] = 32'h0; 
  $readmemh("E:/ICT/src/firmware/fw.mem", ahb_ram_inst0.mem);
  $display("mem[0]=%h (expect: 00010000)  mem[1]=%h (expect: 00000009)", ahb_ram_inst0.mem[0], ahb_ram_inst0.mem[1]);
end

initial begin
  #100_000;
  $display("TIMEOUT");
  $finish;
end

endmodule