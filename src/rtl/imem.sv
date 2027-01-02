
module i_mem #(
    parameter int INSTR_WIDTH = pio_config::INSTR_WIDTH,
    parameter int PC_WIDTH    = pio_config::PC_WIDTH,
    parameter int DEPTH = 1 <<< PC_WIDTH
)(
    input logic clk,
    input logic rst_n,

    input logic write_en,
    input logic [PC_WIDTH-1:0] write_addr,
    input logic [INSTR_WIDTH-1:0] write_data,

    input logic [PC_WIDTH-1:0] read_addr,
    output logic [INSTR_WIDTH-1:0] instruction
);

    logic [INSTR_WIDTH-1:0] mem [0:DEPTH-1];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < DEPTH; i++)
                mem[i] <= '0;
        end else if (write_en) begin
            mem[write_addr] <= write_data;
        end
    end

    always_comb begin
        instruction = mem[read_addr];
    end

endmodule

