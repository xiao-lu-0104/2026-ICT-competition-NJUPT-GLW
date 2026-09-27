module ahb_ram(
  input clk,
  input reset_n,
  input [31:0] haddr,
  input [1:0] htrans,
  input [2:0] hsize,
  input hwrite,
  input [31:0] hwdata,
  output [31:0] hrdata,
  output hready,
  output hresp
);

reg [31:0] mem [0:16383];
reg [31:0] addr_pre;
reg we_pre;
reg [2:0] size_pre;

assign hrdata = mem[addr_pre[15:2]];
assign hready = 1'b1;
assign hresp = 1'b0;

always @(posedge clk or negedge reset_n) begin
  if(!reset_n) begin
    addr_pre <= 0;
    we_pre <= 0;
    size_pre <= 3'b010;
  end
  else begin
    addr_pre <= haddr;
    we_pre <= hready & htrans[1] &hwrite;
    size_pre <= hsize;
  end
end

always @(posedge clk) begin
  if(we_pre) begin
    case(size_pre)
      3'b000: mem[addr_pre[15:2]][8*addr_pre[1:0] +: 8] <= hwdata[8*addr_pre[1:0] +: 8];
      3'b001: mem[addr_pre[15:2]][16*addr_pre[1] +: 16] <= hwdata[16*addr_pre[1] +: 16];
      default: mem[addr_pre[15:2]] <= hwdata;
    endcase
  end
end

endmodule