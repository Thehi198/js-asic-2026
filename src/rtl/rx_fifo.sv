
module rx_fifo #(
    parameter int DATA_WIDTH = pio_config::DATA_WIDTH,
    parameter int FIFO_DEPTH = pio_config::FIFO_DEPTH
)(
    input logic clk,
    input logic rst_n,

    // Write interface
    input logic wr_en,
    input logic [DATA_WIDTH-1:0] wr_data,

    // Read interface
    input logic rd_en,
    output logic [DATA_WIDTH-1:0] rd_data,

    // FIFO status
    output logic full,
    output logic empty,
    output logic [$clog2(FIFO_DEPTH+1)-1:0] count
);

    localparam int ADDR_WIDTH = $clog2(FIFO_DEPTH);

    logic [DATA_WIDTH-1:0] mem [0:FIFO_DEPTH-1];

    logic [ADDR_WIDTH-1:0] wr_ptr;
    logic [ADDR_WIDTH-1:0] rd_ptr;

    assign full  = (count == FIFO_DEPTH);
    assign empty = (count == 0);

    assign rd_data = mem[rd_ptr];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= '0;
            rd_ptr <= '0;
            count  <= '0;
        end else begin

            if (wr_en && !full) begin
                mem[wr_ptr] <= wr_data;
                wr_ptr <= (wr_ptr == FIFO_DEPTH-1) ? '0 : wr_ptr + 1'b1;
            end

            if (rd_en && !empty) begin
                rd_ptr <= (rd_ptr == FIFO_DEPTH-1) ? '0 : rd_ptr + 1'b1;
            end

            case ({wr_en && !full, rd_en && !empty})
                2'b10: count <= count + 1'b1;
                2'b01: count <= count - 1'b1;
                default: count <= count;
            endcase
        end
    end

endmodule

