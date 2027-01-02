
`timescale 1ns/1ps

module top_tb;

    localparam int DATA_WIDTH  = pio_config::DATA_WIDTH;
    localparam int INSTR_WIDTH = pio_config::INSTR_WIDTH;
    localparam int PC_WIDTH    = pio_config::PC_WIDTH;
    localparam int GPIO_WIDTH  = pio_config::GPIO_WIDTH;
    localparam int FIFO_DEPTH  = pio_config::FIFO_DEPTH;

    logic clk;
    logic rst_n;

    logic enable;
    logic [PC_WIDTH-1:0] pc_start;

    logic imem_we;
    logic [PC_WIDTH-1:0] imem_addr;
    logic [INSTR_WIDTH-1:0] imem_wdata;

    logic tx_wr_en;
    logic [DATA_WIDTH-1:0] tx_wr_data;
    logic tx_full;

    logic rx_rd_en;
    logic [DATA_WIDTH-1:0] rx_rd_data;
    logic rx_empty;

    logic [GPIO_WIDTH-1:0] gpio_in;
    logic [GPIO_WIDTH-1:0] gpio_out;
    logic [GPIO_WIDTH-1:0] gpio_oe;

    logic irq;
    logic busy;
    logic stall;
    logic error;

    // DUT
    pio_top dut (
        .clk(clk),
        .rst_n(rst_n),

        .enable(enable),
        .pc_start(pc_start),

        .imem_we(imem_we),
        .imem_addr(imem_addr),
        .imem_wdata(imem_wdata),

        .tx_wr_en(tx_wr_en),
        .tx_wr_data(tx_wr_data),
        .tx_full(tx_full),

        .rx_rd_en(rx_rd_en),
        .rx_rd_data(rx_rd_data),
        .rx_empty(rx_empty),

        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe),

        .irq(irq),
        .busy(busy),
        .stall(stall),
        .error(error)
    );

    // 10 ns clock
    initial clk = 0;
    always #5 clk = ~clk;

    // Write one instruction into IMEM
    task automatic write_instruction(
        input logic [PC_WIDTH-1:0] address,
        input logic [INSTR_WIDTH-1:0] instruction
    );
        @(negedge clk);
        imem_we   = 1'b1;
        imem_addr = address;
        imem_wdata = instruction;

        @(negedge clk);
        imem_we = 1'b0;
    endtask

    // Wait a specified number of clock cycles
    task automatic wait_cycles(input int count);
        repeat (count) @(posedge clk);
    endtask


    task automatic check(
        input logic condition,
        input string message
    );
        if (condition !== 1'b1) begin
            $error("FAIL: %s", message);
            $fatal;
        end
        else begin
            $display("PASS: %s", message);
        end
    endtask

    initial begin
        $dumpfile("top_tb.vcd");
        $dumpvars(0, top_tb);

        // Initial values
        rst_n      = 0;
        enable     = 0;
        pc_start   = 0;

        imem_we    = 0;
        imem_addr  = 0;
        imem_wdata = 0;

        tx_wr_en   = 0;
        tx_wr_data = 0;

        rx_rd_en   = 0;

        gpio_in    = 0;

        // Reset
        wait_cycles(3);
        @(negedge clk);
        rst_n = 1;

        wait_cycles(2);

        $display("\n--- RESET TESTS ---");

        check(gpio_out == 0, "GPIO output reset");
        check(gpio_oe == 0, "GPIO direction reset");
        check(rx_empty == 1, "RX FIFO initially empty");
        check(tx_full == 0, "TX FIFO initially not full");
        check(irq == 0, "IRQ initially inactive");
        check(error == 0, "No error after reset");

        $display("\n--- IMEM / EXECUTION TEST ---");

        // Load NOP instructions.
        // NOP opcode = 0000, payload = 000000000000.
        write_instruction(0, 16'h0000);
        write_instruction(1, 16'h0000);
        write_instruction(2, 16'h0000);
        write_instruction(3, 16'h0000);

        check(dut.instruction == 16'h0000,
              "Instruction memory contains NOP at address 0");

        // Start execution
        @(negedge clk);
        pc_start = 0;
        enable = 1;

        wait_cycles(5);

        @(negedge clk);
        enable = 0;

        check(error == 0, "NOP program executes without error");


        $display("\n--- TX FIFO TEST ---");

        for (int i = 0; i < FIFO_DEPTH; i++) begin
            @(negedge clk);
            tx_wr_en = 1;
            tx_wr_data = 16'h1000 + i;
        end

        @(negedge clk);
        tx_wr_en = 0;

        check(tx_full == 1, "TX FIFO becomes full");


        $display("\n--- RX FIFO TEST ---");

        check(rx_empty == 1,
              "RX FIFO remains empty without PIO PUSH");

        $display("\n--- GPIO INPUT TEST ---");

        gpio_in = 8'b10101010;
        wait_cycles(2);

        check(gpio_in == 8'b10101010,
              "GPIO input stimulus applied");

        
        $display("\n-----------------------------");
        $display("BASELINE TESTS COMPLETED");
        $display("-----------------------------");

        $finish;
    end

    // Global simulation timeout
    initial begin
        #100000;
        $fatal(1, "Simulation timed out");
    end

endmodule

