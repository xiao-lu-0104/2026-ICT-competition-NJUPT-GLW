`timescale 1ns/1ps
//Regression for scheduler restart, address overflow and byte-enable handling.
module tb_fir_sched_ctrl;
  reg clk = 0;
  always #5 clk = ~clk;
  reg reset_n = 0;
  reg bus_wr = 0;
  reg [31:0] bus_addr = 0, bus_raddr = 0, bus_wdata = 0;
  reg [3:0] bus_wstrb = 0;
  wire [31:0] bus_rdata;
  wire fir_start, fir_blen_wr, fir_cont, fir_in_page, fir_out_page;
  wire [8:0] fir_blen;
  wire dma_req;
  wire [31:0] dma_src, dma_dst, dma_len, dma_ctrl;
  reg dma_done = 0, dma_err = 0, fir_done = 0;
  reg inject_error = 0;
  reg inject_output_error = 0, pending_dma_error = 0;
  reg inject_prefetch_error = 0;
  reg [15:0] rng = 16'hACE1;
  integer fir_latency = 6, overlap_cycles = 0;
  reg overlap_error_seen = 0;
  reg alias_mode = 0, expect_store = 0;
  integer dma_delay = 0, fir_delay = 0, requests = 0, requests_before = 0;
  wire dma_ready = (dma_delay == 0) && rng[0];

  fir_sched dut (
    .clk(clk), .reset_n(reset_n),
    .bus_wr(bus_wr), .bus_addr(bus_addr), .bus_raddr(bus_raddr),
    .bus_wdata(bus_wdata), .bus_wstrb(bus_wstrb), .bus_rdata(bus_rdata),
    .fir_start(fir_start), .fir_blen(fir_blen), .fir_blen_wr(fir_blen_wr),
    .fir_cont(fir_cont), .fir_in_page(fir_in_page), .fir_out_page(fir_out_page),
    .fir_busy(fir_delay != 0), .fir_done(fir_done),
    .dma_req(dma_req), .dma_src(dma_src), .dma_dst(dma_dst),
    .dma_len(dma_len), .dma_ctrl(dma_ctrl), .dma_ready(dma_ready),
    .dma_done(dma_done), .dma_err(dma_err)
  );

  always @(posedge clk) begin
    dma_done <= 0;
    dma_err <= 0;
    fir_done <= 0;
    if (reset_n) begin
      rng <= {rng[14:0], rng[15] ^ rng[13] ^ rng[12] ^ rng[10]};
      if (dma_delay != 0 && fir_delay != 0) overlap_cycles <= overlap_cycles + 1;
      if (dma_req && dma_ready) begin
        requests <= requests + 1;
        if (alias_mode) begin
          if ((dma_src[31:16] == 16'h4000) != expect_store)
            $fatal(1, "Prefetch bypassed an aliasing older store");
          expect_store <= !expect_store;
        end
        dma_delay <= 2 + (requests % 7);
        pending_dma_error <= inject_error ||
                             (inject_output_error && dma_src[31:16] == 16'h4000) ||
                             (inject_prefetch_error && dma_src == 32'h2020);
        if (dma_len != 32 || dma_src[3:0] != 0 || dma_dst[3:0] != 0)
          $fatal(1, "Malformed DMA request");
      end else if (dma_delay != 0) begin
        dma_delay <= dma_delay - 1;
        if (dma_delay == 1) begin
          dma_done <= !pending_dma_error;
          dma_err <= pending_dma_error;
          if (pending_dma_error && fir_delay != 0) overlap_error_seen <= 1;
        end
      end
      if (fir_start) fir_delay <= fir_latency;
      else if (fir_delay != 0) begin
        fir_delay <= fir_delay - 1;
        if (fir_delay == 1) fir_done <= 1;
      end
    end else begin
      dma_delay <= 0; fir_delay <= 0; requests <= 0;
      pending_dma_error <= 0; rng <= 16'hACE1;
    end
  end

  reg request_stalled = 0;
  reg [127:0] held_request;
  always @(posedge clk) begin
    if (!reset_n) request_stalled <= 0;
    else begin
      if (request_stalled && (!dma_req || {dma_src,dma_dst,dma_len,dma_ctrl} !== held_request))
        $fatal(1, "DMA request changed under backpressure");
      request_stalled <= dma_req && !dma_ready;
      held_request <= {dma_src,dma_dst,dma_len,dma_ctrl};
    end
  end

  task write_reg;
    input [31:0] address, value;
    input [3:0] strobes;
    begin
      @(negedge clk);
      bus_wr = 1; bus_addr = address; bus_wdata = value; bus_wstrb = strobes;
      @(negedge clk);
      bus_wr = 0;
    end
  endtask

  task configure;
    input [31:0] source, destination, stride, blocks;
    begin
      write_reg('h308, source, 15);
      write_reg('h30c, destination, 15);
      write_reg('h310, stride, 15);
      write_reg('h314, 16, 15);
      write_reg('h318, blocks, 15);
    end
  endtask

  task run_check;
    input [7:0] expected_error;
    input [31:0] expected_blocks;
    integer cycles;
    reg [31:0] status;
    begin
      write_reg('h300, 5, 15);
      bus_raddr = 'h304;
      cycles = 0;
      status = 0;
      while (!(status[1] || status[2]) && cycles < 10000) begin
        @(negedge clk);
        status = bus_rdata;
        cycles = cycles + 1;
      end
      if (cycles == 10000 || status[23:16] != expected_error ||
          status[2] != (expected_error != 0) || status[1] != (expected_error == 0))
        $fatal(1, "Unexpected completion status %h error=%h", status, expected_error);
      repeat (2) @(negedge clk);
      bus_raddr = 'h31c;
      #1;
      if (dut.busy_w || fir_delay != 0) $fatal(1, "Completion before FIR drained");
      if (bus_rdata != expected_blocks)
        $fatal(1, "Unexpected completed-block count %d", bus_rdata);
    end
  endtask

  initial begin
    #20; reset_n = 1;
    configure('h2000, 'h4000, 32, 2);
    write_reg('h308, 'hffff3000, 3);
    bus_raddr = 'h308; #1;
    if (bus_rdata != 'h3000) $fatal(1, "Byte write changed disabled lanes");
    write_reg('h308, 'h90000000, 8);
    run_check(1, 0);
    if (requests != 0) $fatal(1, "Invalid configuration started DMA");

    configure('h2000, 'h4000, 32, 4);
    fork
      run_check(0, 4);
      begin
        wait (dut.busy_w);
        write_reg('h314, 32, 15);
        write_reg('h318, 1, 15);
        write_reg('h300, 5, 15);
      end
    join
    bus_raddr = 'h314; #1;
    if (bus_rdata != 16) $fatal(1, "Busy run changed block length");
    if (requests != 8) $fatal(1, "Expected one load and store per block");

    configure('h2000, 'h4000, 32'hfffffff0, 2);
    run_check(2, 1);
    //A clean start must recover after overflow, even with sticky error set.
    configure('h2000, 'h4000, 32, 1);
    run_check(0, 1);

    configure('hfff0, 'h4000, 32, 1);
    run_check(2, 0);
    configure('h2000, 'h4000, 32, 1);
    run_check(0, 1);

    inject_error = 1;
    configure('h2000, 'h4000, 32, 1);
    run_check('h10, 0);
    inject_error = 0;
    configure('h2000, 'h4000, 32, 1);
    run_check(0, 1);
    inject_output_error = 1;
    configure('h2000, 'h4000, 32, 2);
    run_check('h20, 0);
    inject_output_error = 0;
    configure('h2000, 'h4000, 32, 1);
    run_check(0, 1);
    fir_latency = 80;
    inject_prefetch_error = 1;
    configure('h2000, 'h4000, 32, 4);
    run_check('h10, 0);
    if (!overlap_error_seen) $fatal(1, "No DMA error during active FIR tested");
    inject_prefetch_error = 0;
    configure('h2000, 'h4000, 32, 4);
    run_check(0, 4);
    if (overlap_cycles == 0) $fatal(1, "No DMA/FIR overlap tested");
    alias_mode = 1; expect_store = 0;
    configure('h2000, 'h2020, 32, 4);
    run_check(0, 4);
    alias_mode = 0;
    configure('h2000, 'h4000, 32, 4);
    write_reg('h300, 5, 15);
    wait (dma_delay != 0 && fir_delay != 0);
    @(negedge clk); reset_n = 0;
    repeat (3) @(negedge clk);
    reset_n = 1;
    configure('h2000, 'h4000, 32, 4);
    run_check(0, 4);
    fir_latency = 6;
    requests_before = requests;
    configure('h2000, 'h4000, 32, 256);
    run_check(0, 256);
    if (requests != requests_before + 512) $fatal(1, "Maximum run lost DMA tasks");
    bus_raddr = 'h304; #1;
    if (bus_rdata[15:8] != 255) $fatal(1, "Terminal block index overflowed");
    $display("SCHED CONTROL ALL PASS");
    $finish;
  end
  initial begin #500000; $fatal(1, "Scheduler control watchdog"); end
endmodule
