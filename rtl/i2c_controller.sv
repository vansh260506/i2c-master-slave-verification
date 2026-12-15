// ============================================================================
// 1. I2C MASTER CONTROLLER (7-bit Addressing, Single-Byte Write/Read)
// ============================================================================
module i2c_master (
  input  logic       clk,
  input  logic       rst,
  input  logic       start,
  input  logic       rw,          // 0 = Write to Slave, 1 = Read from Slave
  input  logic [6:0] addr,
  input  logic [7:0] data_in,
  output logic [7:0] data_out,
  output logic       busy,
  output logic       done,
  output logic       ack_error,
  inout  wire        sda,         // Open-drain SDA
  inout  wire        scl          // Open-drain SCL
);
  typedef enum logic [3:0] {
    IDLE, START_COND, SEND_ADDR, ADDR_ACK,
    WRITE_DATA, READ_DATA, DATA_ACK, STOP_COND, COMPLETE
  } state_t;

  state_t state;
  logic [7:0] shift_reg;
  logic [3:0] bit_cnt;
  logic [1:0] phase;      // 4-phase SCL generator (0:low, 1:rising, 2:high, 3:falling)
  logic       sda_oe;     // 1 = pull SDA low (0), 0 = release (Z)
  logic       scl_oe;     // 1 = pull SCL low (0), 0 = release (Z)

  assign sda = sda_oe ? 1'b0 : 1'bz;
  assign scl = scl_oe ? 1'b0 : 1'bz;

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      state     <= IDLE;
      sda_oe    <= 1'b0;
      scl_oe    <= 1'b0;
      busy      <= 1'b0;
      done      <= 1'b0;
      ack_error <= 1'b0;
      data_out  <= 8'h00;
      phase     <= 2'd0;
      bit_cnt   <= 4'd0;
    end else begin
      done <= 1'b0;

      if (state == IDLE) begin
        sda_oe <= 1'b0;
        scl_oe <= 1'b0;
        phase  <= 2'd0;
        if (start) begin
          busy      <= 1'b1;
          ack_error <= 1'b0;
          shift_reg <= {addr, rw};
          bit_cnt   <= 4'd7;
          state     <= START_COND;
        end else begin
          busy <= 1'b0;
        end
      end else begin
        phase <= phase + 2'd1;

        case (state)
          // START: Pull SDA low while SCL is high
          START_COND: begin
            case (phase)
              2'd0: begin sda_oe <= 1'b0; scl_oe <= 1'b0; end
              2'd1: begin sda_oe <= 1'b1; scl_oe <= 1'b0; end
              2'd2: begin sda_oe <= 1'b1; scl_oe <= 1'b0; end
              2'd3: begin sda_oe <= 1'b1; scl_oe <= 1'b1; state <= SEND_ADDR; end
            endcase
          end

          // Send 7-bit Slave Address + R/W bit (MSB first)
          SEND_ADDR: begin
            case (phase)
              2'd0: begin scl_oe <= 1'b1; sda_oe <= ~shift_reg[bit_cnt]; end
              2'd1: begin scl_oe <= 1'b0; end
              2'd2: begin scl_oe <= 1'b0; end
              2'd3: begin
                scl_oe <= 1'b1;
                if (bit_cnt == 0) begin
                  sda_oe <= 1'b0;
                  state  <= ADDR_ACK;
                end else begin
                  bit_cnt <= bit_cnt - 4'd1;
                end
              end
            endcase
          end

          // Sample Slave ACK on 9th clock
          ADDR_ACK: begin
            case (phase)
              2'd0: begin scl_oe <= 1'b1; sda_oe <= 1'b0; end
              2'd1: begin scl_oe <= 1'b0; end
              2'd2: begin
                if (sda !== 1'b0) ack_error <= 1'b1;
              end
              2'd3: begin
                scl_oe  <= 1'b1;
                bit_cnt <= 4'd7;
                if (ack_error) begin
                  state <= STOP_COND;
                end else if (rw == 1'b0) begin
                  shift_reg <= data_in;
                  state     <= WRITE_DATA;
                end else begin
                  shift_reg <= 8'h00;
                  state     <= READ_DATA;
                end
              end
            endcase
          end

          // Master transmits 8 data bits to Slave
          WRITE_DATA: begin
            case (phase)
              2'd0: begin scl_oe <= 1'b1; sda_oe <= ~shift_reg[bit_cnt]; end
              2'd1: begin scl_oe <= 1'b0; end
              2'd2: begin scl_oe <= 1'b0; end
              2'd3: begin
                scl_oe <= 1'b1;
                if (bit_cnt == 0) begin
                  sda_oe <= 1'b0;
                  state  <= DATA_ACK;
                end else begin
                  bit_cnt <= bit_cnt - 4'd1;
                end
              end
            endcase
          end

          // Master receives 8 data bits from Slave
          READ_DATA: begin
            case (phase)
              2'd0: begin scl_oe <= 1'b1; sda_oe <= 1'b0; end
              2'd1: begin scl_oe <= 1'b0; end
              2'd2: begin shift_reg[bit_cnt] <= sda; end
              2'd3: begin
                scl_oe <= 1'b1;
                if (bit_cnt == 0) begin
                  data_out <= {shift_reg[7:1], sda};
                  state    <= DATA_ACK;
                end else begin
                  bit_cnt <= bit_cnt - 4'd1;
                end
              end
            endcase
          end

          // 9th clock after data byte
          DATA_ACK: begin
            case (phase)
              2'd0: begin scl_oe <= 1'b1; sda_oe <= 1'b0; end
              2'd1: begin scl_oe <= 1'b0; end
              2'd2: begin
                if (rw == 1'b0 && sda !== 1'b0) ack_error <= 1'b1;
              end
              2'd3: begin scl_oe <= 1'b1; sda_oe <= 1'b1; state <= STOP_COND; end
            endcase
          end

          // STOP: Release SDA high while SCL is high
          STOP_COND: begin
            case (phase)
              2'd0: begin scl_oe <= 1'b1; sda_oe <= 1'b1; end
              2'd1: begin scl_oe <= 1'b0; sda_oe <= 1'b1; end
              2'd2: begin scl_oe <= 1'b0; sda_oe <= 1'b0; end
              2'd3: begin scl_oe <= 1'b0; sda_oe <= 1'b0; state <= COMPLETE; end
            endcase
          end

          COMPLETE: begin
            busy  <= 1'b0;
            done  <= 1'b1;
            state <= IDLE;
          end
        endcase
      end
    end
  end
endmodule

// ============================================================================
// 2. I2C SLAVE DEVICE (7-Bit Address = 7'h50, Internal 8-bit Register)
// ============================================================================
module i2c_slave #(
  parameter logic [6:0] SLAVE_ADDR = 7'h50
)(
  input  logic       rst,
  output logic [7:0] mem_reg,
  inout  wire        sda,
  inout  wire        scl
);
  typedef enum logic [2:0] {
    SLV_IDLE, SLV_ADDR, SLV_ADDR_ACK, SLV_WRITE, SLV_READ, SLV_DATA_ACK
  } slv_state_t;

  slv_state_t state;
  logic [7:0] rx_shift;
  logic [3:0] bit_cnt;
  logic       rw_bit;
  logic       sda_oe;

  assign sda = sda_oe ? 1'b0 : 1'bz;

  // Detect START condition (SDA falls while SCL is high)
  always @(negedge sda or posedge rst) begin
    if (rst) begin
      state   <= SLV_IDLE;
      bit_cnt <= 4'd7;
      sda_oe  <= 1'b0;
      mem_reg <= 8'hA5;
    end else if (scl === 1'b1) begin
      state   <= SLV_ADDR;
      bit_cnt <= 4'd7;
      sda_oe  <= 1'b0;
    end
  end

  // Detect STOP condition (SDA rises while SCL is high)
  always @(posedge sda) begin
    if (scl === 1'b1) begin
      state  <= SLV_IDLE;
      sda_oe <= 1'b0;
    end
  end

  // Sample SDA on rising edge of SCL
  always @(posedge scl) begin
    case (state)
      SLV_ADDR: begin
        rx_shift[bit_cnt] <= sda;
        if (bit_cnt == 0) begin
          if ({rx_shift[7:1], sda} == {SLAVE_ADDR, 1'b0} ||
              {rx_shift[7:1], sda} == {SLAVE_ADDR, 1'b1}) begin
            rw_bit <= sda;
            state  <= SLV_ADDR_ACK;
          end else begin
            state  <= SLV_IDLE;
          end
        end else begin
          bit_cnt <= bit_cnt - 4'd1;
        end
      end

      SLV_WRITE: begin
        rx_shift[bit_cnt] <= sda;
        if (bit_cnt == 0) begin
          mem_reg <= {rx_shift[7:1], sda};
          state   <= SLV_DATA_ACK;
        end else begin
          bit_cnt <= bit_cnt - 4'd1;
        end
      end

      SLV_READ: begin
        if (bit_cnt == 0) state <= SLV_DATA_ACK;
        else bit_cnt <= bit_cnt - 4'd1;
      end
    endcase
  end

  // Drive SDA (ACK or Read Data) on falling edge of SCL
  always @(negedge scl) begin
    case (state)
      SLV_ADDR_ACK: sda_oe <= 1'b1;
      SLV_ADDR:     sda_oe <= 1'b0;
      SLV_WRITE:    sda_oe <= 1'b0;
      SLV_READ:     sda_oe <= ~mem_reg[bit_cnt];
      SLV_DATA_ACK: sda_oe <= (rw_bit == 1'b0) ? 1'b1 : 1'b0;
      default:      sda_oe <= 1'b0;
    endcase
  end

  // Advance state after ACK clock completes
  always @(negedge scl) begin
    if (state == SLV_ADDR_ACK && sda_oe) begin
      bit_cnt <= 4'd7;
      state   <= (rw_bit == 1'b0) ? SLV_WRITE : SLV_READ;
      if (rw_bit == 1'b1) sda_oe <= ~mem_reg[7];
      else sda_oe <= 1'b0;
    end else if (state == SLV_DATA_ACK && (sda_oe || rw_bit == 1'b1)) begin
      sda_oe <= 1'b0;
      state  <= SLV_IDLE;
    end
  end
endmodule

// ============================================================================
// 3. TOP-LEVEL I2C SYSTEM (Master + Slave + Open-Drain Pullups)
// ============================================================================
module i2c_system_top (
  input  logic       clk,
  input  logic       rst,
  input  logic       start,
  input  logic       rw,
  input  logic [6:0] addr,
  input  logic [7:0] data_in,
  output logic [7:0] data_out,
  output logic [7:0] slave_mem,
  output logic       busy,
  output logic       done,
  output logic       ack_error,
  output logic       sda_mon,
  output logic       scl_mon
);
  wire sda;
  wire scl;

  pullup p1(sda);
  pullup p2(scl);

  assign sda_mon = sda;
  assign scl_mon = scl;

  i2c_master u_master (
    .clk       (clk),
    .rst       (rst),
    .start     (start),
    .rw        (rw),
    .addr      (addr),
    .data_in   (data_in),
    .data_out  (data_out),
    .busy      (busy),
    .done      (done),
    .ack_error (ack_error),
    .sda       (sda),
    .scl       (scl)
  );

  i2c_slave #(.SLAVE_ADDR(7'h50)) u_slave (
    .rst     (rst),
    .mem_reg (slave_mem),
    .sda     (sda),
    .scl     (scl)
  );
endmodule