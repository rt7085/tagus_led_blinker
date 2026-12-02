//==============================================================================
// tdm_rx_slave  --  TDM (audio) to AXI4-Stream receiver, slave (external clocks)
//------------------------------------------------------------------------------
// BCLK and FSYNC are INPUTS from an external source (codec, ADC, ...). The
// module deserializes up to 4 data lanes, 2..16 slots per frame, 8..32 bit
// slots, and streams the samples out on AXI4-Stream. Configuration/status via
// AXI4-Lite. Intended for use as an RTL module reference in a Vivado 2025.2
// block design. Uses Xilinx XPM macros (xpm_fifo_async, xpm_cdc_*).
//
// Block diagram
//
//   sdata[L] --+                  +-------------+      +-----------+
//   fsync   ---+--> sampling --> |  tdm_rx_slave_core   | ---> | xpm async | --> m_axis_*
//   bclk    ------>  (bclk)      | (bclk)      |      |   FIFO    |   (m_axis_aclk)
//                                +------+------+      +-----------+
//                                       | status/events (CDC)
//   s_axi_* <-----> tdm_rx_slave_regs <----------+  config (CDC handshake)
//   (s_axi_aclk)    irq <--
//
// Clock domains: bclk (TDM), s_axi_aclk (registers), m_axis_aclk (stream); all
// three are treated as asynchronous to each other.
//
// Parameters
//   NUM_LANES          1..4    serial data inputs sharing BCLK/FSYNC
//   MAX_SLOTS          2..16   maximum slots per frame
//   FIFO_DEPTH         power of 2, >= 2*MAX_SLOTS (default 512)
//   C_S_AXI_ADDR_WIDTH >= 7
//   BCLK_LOSS_DEFAULT  reset value of the BCLK_TIMEOUT register
//
// Other ports
//   bclk      in   TDM bit clock (<= 50 MHz at the FPGA pin)
//   fsync     in   TDM frame sync
//   sdata     in   serial data, one bit per lane
//
// Register map: see tdm_rx_slave_regs below.
//==============================================================================
module tdm_rx_slave #(
    parameter NUM_LANES          = 1,      // serial data lanes (1..4)
    parameter MAX_SLOTS          = 16,     // maximum slots per frame (2..16)
    parameter FIFO_DEPTH         = 512,    // CDC FIFO depth in beats (power of 2, >= 2*MAX_SLOTS)
    parameter C_S_AXI_ADDR_WIDTH = 7,      // AXI4-Lite address width (>= 7)
    parameter BCLK_LOSS_DEFAULT  = 10000   // reset value of BCLK_TIMEOUT (aclk cycles)
) (
    //--------------------------------------------------------------------------
    // TDM interface (slave: BCLK and FSYNC come from the source)
    //--------------------------------------------------------------------------
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 bclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF NONE" *)
    input  wire                         bclk,        // TDM bit clock
    input  wire                         fsync,       // TDM frame sync
    input  wire [NUM_LANES-1:0]         sdata,       // serial data inputs

    //--------------------------------------------------------------------------
    // AXI4-Lite slave (register access), clocked by s_axi_aclk
    //--------------------------------------------------------------------------
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 s_axi_aclk CLK", X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axi, ASSOCIATED_RESET s_axi_aresetn" *)
    input  wire                         s_axi_aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 s_axi_aresetn RST", X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire                         s_axi_aresetn,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWADDR" *)  input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWPROT" *)  input  wire [2:0]  s_axi_awprot,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWVALID" *) input  wire        s_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWREADY" *) output wire        s_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WDATA" *)   input  wire [31:0] s_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WSTRB" *)   input  wire [3:0]  s_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WVALID" *)  input  wire        s_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WREADY" *)  output wire        s_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BRESP" *)   output wire [1:0]  s_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BVALID" *)  output wire        s_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BREADY" *)  input  wire        s_axi_bready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARADDR" *)  input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARPROT" *)  input  wire [2:0]  s_axi_arprot,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARVALID" *) input  wire        s_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARREADY" *) output wire        s_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RDATA" *)   output wire [31:0] s_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RRESP" *)   output wire [1:0]  s_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RVALID" *)  output wire        s_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RREADY" *)  input  wire        s_axi_rready,

    //--------------------------------------------------------------------------
    // AXI4-Stream master (received samples), clocked by m_axis_aclk
    //   TDATA : NUM_LANES x 32 bit, lane l at [32*l +: 32], MSB aligned samples
    //   TUSER : [31:0] frame counter, [35:32] slot index, [36] frame error flag, [39:37] 0
    //   TLAST : last slot of the frame
    //--------------------------------------------------------------------------
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 m_axis_aclk CLK", X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF m_axis, ASSOCIATED_RESET m_axis_aresetn" *)
    input  wire                         m_axis_aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 m_axis_aresetn RST", X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire                         m_axis_aresetn,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TDATA" *)  output wire [32*NUM_LANES-1:0] m_axis_tdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TVALID" *) output wire        m_axis_tvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TREADY" *) input  wire        m_axis_tready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TLAST" *)  output wire        m_axis_tlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis TUSER" *)  output wire [39:0] m_axis_tuser,

    //--------------------------------------------------------------------------
    // Interrupt, level high, synchronous to s_axi_aclk
    //--------------------------------------------------------------------------
    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 irq INTERRUPT", X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    output wire                         irq
);


    //--------------------------------------------------------------------------
    // Derived constants
    //--------------------------------------------------------------------------
    localparam W      = 32*NUM_LANES + 38;       // FIFO entry width, see tdm_rx_slave_core
    localparam CNT_W  = $clog2(FIFO_DEPTH) + 1;  // width of FIFO write data count
    localparam BW     = 1 + 21 + 16 + 16;        // configuration bundle width

    //--------------------------------------------------------------------------
    // Reset synchronizers (CDC: async reset inputs -> bclk, async assert /
    // synchronous release).
    //   rst_hard_n : s_axi_aresetn only (resets the configuration copy)
    //   core_rst_n : hard reset, stream reset and soft reset (resets datapath+FIFO)
    //--------------------------------------------------------------------------
    wire soft_level;
    wire rst_hard_n, rst_m_n, rst_sw_n;
    xpm_cdc_async_rst #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .RST_ACTIVE_HIGH(0))
        u_rst_hard (.src_arst(s_axi_aresetn),  .dest_clk(bclk), .dest_arst(rst_hard_n));
    xpm_cdc_async_rst #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .RST_ACTIVE_HIGH(0))
        u_rst_strm (.src_arst(m_axis_aresetn), .dest_clk(bclk), .dest_arst(rst_m_n));
    xpm_cdc_async_rst #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .RST_ACTIVE_HIGH(0))
        u_rst_soft (.src_arst(~soft_level),    .dest_clk(bclk), .dest_arst(rst_sw_n));
    wire core_rst_n = rst_hard_n & rst_m_n & rst_sw_n;

    //--------------------------------------------------------------------------
    // Register file (aclk domain)
    //--------------------------------------------------------------------------
    wire        enable_eff;
    wire [20:0] fmt_act;
    wire [15:0] flen_act, fwid_act;
    wire        running_a, locked_a, hb_a, ovf_pulse_a, sync_pulse_a;
    wire [31:0] fcnt_a;

    tdm_rx_slave_regs #(.C_ADDR_W(C_S_AXI_ADDR_WIDTH), .NUM_LANES(NUM_LANES), .MAX_SLOTS(MAX_SLOTS),
              .FIFO_DEPTH(FIFO_DEPTH), .IS_MASTER(0), .TIMEOUT_DEF(BCLK_LOSS_DEFAULT)) u_regs (
        .aclk(s_axi_aclk), .aresetn(s_axi_aresetn),
        .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid), .s_axi_awready(s_axi_awready),
        .s_axi_wdata(s_axi_wdata),   .s_axi_wstrb(s_axi_wstrb),
        .s_axi_wvalid(s_axi_wvalid), .s_axi_wready(s_axi_wready),
        .s_axi_bresp(s_axi_bresp),   .s_axi_bvalid(s_axi_bvalid), .s_axi_bready(s_axi_bready),
        .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid), .s_axi_arready(s_axi_arready),
        .s_axi_rdata(s_axi_rdata),   .s_axi_rresp(s_axi_rresp),
        .s_axi_rvalid(s_axi_rvalid), .s_axi_rready(s_axi_rready),
        .running_s(running_a), .locked_s(locked_a), .hb_s(hb_a), .fcnt_s(fcnt_a),
        .ovf_pulse(ovf_pulse_a), .sync_pulse(sync_pulse_a),
        .enable_eff(enable_eff), .fmt_act(fmt_act), .flen_act(flen_act), .fwid_act(fwid_act),
        .soft_level(soft_level), .irq(irq));

    //--------------------------------------------------------------------------
    // CDC: configuration, aclk -> bclk (xpm_cdc_handshake)
    // The whole bundle {enable, format, frame_len, fsync_width} crosses together
    // so ENABLE can never arrive before the format bits it depends on.
    // The sender below starts a transfer whenever the bundle changes.
    //--------------------------------------------------------------------------
    wire [BW-1:0] bundle_in = {enable_eff, fmt_act, flen_act, fwid_act};
    reg  [BW-1:0] hs_data;
    reg           hs_send;
    reg  [1:0]    hs_st;
    wire          hs_rcv;
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            hs_data <= {BW{1'b0}};  hs_send <= 1'b0;  hs_st <= 2'd0;
        end else begin
            case (hs_st)
                2'd0: if (bundle_in != hs_data) begin  // change detected: capture
                          hs_data <= bundle_in;  hs_st <= 2'd1;
                      end
                2'd1: begin hs_send <= 1'b1;  hs_st <= 2'd2; end   // data stable: send
                2'd2: if (hs_rcv) begin hs_send <= 1'b0;  hs_st <= 2'd3; end
                2'd3: if (!hs_rcv) hs_st <= 2'd0;                   // handshake finished
            endcase
        end
    end

    wire [BW-1:0] hs_out;
    wire          hs_req;
    xpm_cdc_handshake #(.DEST_EXT_HSK(0), .DEST_SYNC_FF(4), .INIT_SYNC_FF(0),
                        .SIM_ASSERT_CHK(0), .SRC_SYNC_FF(4), .WIDTH(BW)) u_cfg_hs (
        .src_clk(s_axi_aclk), .src_in(hs_data), .src_send(hs_send), .src_rcv(hs_rcv),
        .dest_clk(bclk), .dest_out(hs_out), .dest_req(hs_req), .dest_ack(1'b0));

    // bclk-domain copy of the configuration. Only the hard reset clears it, so a
    // soft reset keeps the configuration and ENABLE.
    reg [BW-1:0] cfg_b;
    always @(posedge bclk or negedge rst_hard_n) begin
        if (!rst_hard_n)   cfg_b <= {BW{1'b0}};
        else if (hs_req)   cfg_b <= hs_out;
    end
    wire        enable_s   = cfg_b[53];
    wire [5:0]  slot_width = cfg_b[37:32];
    wire [5:0]  data_width = cfg_b[43:38];
    wire [4:0]  num_slots  = {1'b0, cfg_b[47:44]} + 5'd1;
    wire [1:0]  data_delay = cfg_b[49:48];
    wire        fsync_pol  = cfg_b[50];
    wire        fsync_mode = cfg_b[51];   // master only (50% duty)
    wire        bclk_edge  = cfg_b[52];   // 0: sample on rising edge, 1: on falling edge
    wire [15:0] frame_len  = cfg_b[31:16];
    wire [15:0] fsync_wid  = cfg_b[15:0];

    //--------------------------------------------------------------------------
    // Input sampling (bclk domain)
    // Data (and FSYNC in the slave) are captured on the configured BCLK edge.
    // Falling-edge sampling uses a negedge flop followed by the common posedge
    // register, so all later logic runs on the rising edge only. Both paths
    // have the same latency (the value is visible one rising edge after the
    // sampling edge).
    //--------------------------------------------------------------------------
    reg [NUM_LANES-1:0] sd_neg = {NUM_LANES{1'b0}};
    reg [NUM_LANES-1:0] sd_s   = {NUM_LANES{1'b0}};
    always @(negedge bclk) sd_neg <= sdata;                   // falling-edge capture
    always @(posedge bclk) sd_s   <= bclk_edge ? sd_neg : sdata;

    // FSYNC sampling and frame start detection (slave only).
    // fstart is high for one cycle when the active FSYNC edge appears in the
    // registered domain: rising edge if FSYNC_POL=0, falling edge if FSYNC_POL=1.
    reg fs_neg  = 1'b0;
    reg fs_s    = 1'b0;
    reg fs_prev = 1'b0;
    always @(negedge bclk) fs_neg <= fsync;
    always @(posedge bclk) begin
        fs_s    <= bclk_edge ? fs_neg : fsync;
        fs_prev <= fs_s;
    end
    wire fstart = (fs_s != fs_prev) && (fs_s == ~fsync_pol);

    //--------------------------------------------------------------------------
    // Datapath core (bclk)
    //--------------------------------------------------------------------------
    wire              fifo_wr, fifo_busy;
    wire [W-1:0]      fifo_din;
    wire [CNT_W-1:0]  fifo_wr_count;
    wire              running_b, locked_b, ovf_ev_b, sync_ev_b;
    wire [31:0]       fcnt_b;

    tdm_rx_slave_core #(.NUM_LANES(NUM_LANES), .MAX_SLOTS(MAX_SLOTS), .FIFO_DEPTH(FIFO_DEPTH),
              .CNT_W(CNT_W), .IS_MASTER(0)) u_core (
        .bclk(bclk), .rst_n(core_rst_n),
        .enable_s(enable_s), .slot_width(slot_width), .data_width(data_width),
        .num_slots(num_slots), .data_delay(data_delay), .frame_len_chk(frame_len),
        .fstart(fstart), .sd_s(sd_s),
        .fifo_wr(fifo_wr), .fifo_din(fifo_din), .fifo_busy(fifo_busy), .fifo_wr_count(fifo_wr_count),
        .running(running_b), .locked(locked_b), .fcnt(fcnt_b),
        .ovf_ev(ovf_ev_b), .sync_ev(sync_ev_b));

    // BCLK heartbeat: toggles every 16 BCLKs, used by the BCLK-loss monitor
    reg [3:0] hb_cnt;
    reg       hb;
    always @(posedge bclk) begin
        if (!core_rst_n) begin hb_cnt <= 4'd0; hb <= 1'b0; end
        else begin
            hb_cnt <= hb_cnt + 4'd1;
            if (hb_cnt == 4'd15) hb <= ~hb;
        end
    end

    //--------------------------------------------------------------------------
    // CDC: status bclk -> aclk
    //   flags      : xpm_cdc_single (quasi static)
    //   frame count: xpm_cdc_gray   (increments by 1)
    //   events     : xpm_cdc_pulse  (one pulse per event, events are >= 1 frame apart)
    //--------------------------------------------------------------------------
    xpm_cdc_single #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .SIM_ASSERT_CHK(0), .SRC_INPUT_REG(0))
        u_x_run (.src_clk(1'b0), .src_in(running_b), .dest_clk(s_axi_aclk), .dest_out(running_a));
    xpm_cdc_single #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .SIM_ASSERT_CHK(0), .SRC_INPUT_REG(0))
        u_x_lock (.src_clk(1'b0), .src_in(locked_b), .dest_clk(s_axi_aclk), .dest_out(locked_a));
    xpm_cdc_single #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .SIM_ASSERT_CHK(0), .SRC_INPUT_REG(0))
        u_x_hb (.src_clk(1'b0), .src_in(hb), .dest_clk(s_axi_aclk), .dest_out(hb_a));
    xpm_cdc_gray #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .REG_OUTPUT(1), .SIM_ASSERT_CHK(0),
                   .SIM_LOSSLESS_GRAY_CHK(0), .WIDTH(32))
        u_x_fcnt (.src_clk(bclk), .src_in_bin(fcnt_b), .dest_clk(s_axi_aclk), .dest_out_bin(fcnt_a));
    xpm_cdc_pulse #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .REG_OUTPUT(1), .RST_USED(0), .SIM_ASSERT_CHK(0))
        u_x_ovf (.src_clk(bclk), .src_rst(1'b0), .src_pulse(ovf_ev_b),
                 .dest_clk(s_axi_aclk), .dest_rst(1'b0), .dest_pulse(ovf_pulse_a));
    xpm_cdc_pulse #(.DEST_SYNC_FF(4), .INIT_SYNC_FF(0), .REG_OUTPUT(1), .RST_USED(0), .SIM_ASSERT_CHK(0))
        u_x_sync (.src_clk(bclk), .src_rst(1'b0), .src_pulse(sync_ev_b),
                  .dest_clk(s_axi_aclk), .dest_rst(1'b0), .dest_pulse(sync_pulse_a));

    //--------------------------------------------------------------------------
    // CDC FIFO bclk -> m_axis_aclk (xpm_fifo_async, first-word-fall-through)
    // The FIFO reset is registered in the write clock domain because the XPM
    // FIFO expects a reset that is synchronous to wr_clk.
    //--------------------------------------------------------------------------
    reg rst_fifo_q = 1'b1;
    always @(posedge bclk) rst_fifo_q <= ~core_rst_n;

    wire [W-1:0] fifo_dout;
    wire         fifo_empty, rd_busy;
    wire         rd_en = m_axis_tready & m_axis_tvalid;

    xpm_fifo_async #(
        .CDC_SYNC_STAGES(2), .DOUT_RESET_VALUE("0"), .ECC_MODE("no_ecc"),
        .FIFO_MEMORY_TYPE("auto"), .FIFO_READ_LATENCY(0), .FIFO_WRITE_DEPTH(FIFO_DEPTH),
        .FULL_RESET_VALUE(0), .PROG_EMPTY_THRESH(10), .PROG_FULL_THRESH(10),
        .RD_DATA_COUNT_WIDTH(CNT_W), .READ_DATA_WIDTH(W), .READ_MODE("fwft"),
        .RELATED_CLOCKS(0), .SIM_ASSERT_CHK(0), .USE_ADV_FEATURES("0004"),
        .WAKEUP_TIME(0), .WRITE_DATA_WIDTH(W), .WR_DATA_COUNT_WIDTH(CNT_W)
    ) u_fifo (
        .rst(rst_fifo_q),
        .wr_clk(bclk),  .wr_en(fifo_wr & ~fifo_busy), .din(fifo_din),
        .wr_data_count(fifo_wr_count), .wr_rst_busy(fifo_busy),
        .rd_clk(m_axis_aclk), .rd_en(rd_en & ~rd_busy), .dout(fifo_dout),
        .empty(fifo_empty), .rd_rst_busy(rd_busy),
        .sleep(1'b0), .injectsbiterr(1'b0), .injectdbiterr(1'b0)
    );

    // AXI4-Stream output straight from the FIFO output (FWFT: dout is valid
    // whenever the FIFO is not empty).
    assign m_axis_tvalid = ~fifo_empty & ~rd_busy;
    assign m_axis_tdata  = fifo_dout[32*NUM_LANES-1:0];
    assign m_axis_tlast  = fifo_dout[32*NUM_LANES+37];
    assign m_axis_tuser  = {3'b000,
                            fifo_dout[32*NUM_LANES+36],            // error flag
                            fifo_dout[32*NUM_LANES+32 +: 4],       // slot index
                            fifo_dout[32*NUM_LANES +: 32]};        // frame counter
endmodule

//==============================================================================
// tdm_rx_slave_regs  --  AXI4-Lite register file, counters, interrupt, BCLK-loss monitor
//------------------------------------------------------------------------------
// Clock domain : aclk (= s_axi_aclk). Status coming from the bclk domain arrives
//                already synchronized (see top level).
//
// Register map (byte offsets, 32-bit registers)
//   0x00 ID              RO   [31:16]=0x5444 "TD", [15:8]=0x01 slave/0x02 master, [7:0]=version
//   0x04 CAPS            RO   [3:0] NUM_LANES, [11:4] MAX_SLOTS, [31:16] FIFO_DEPTH (clamped)
//   0x08 CTRL            RW   [0] ENABLE, [1] SOFT_RESET (self clearing), [2] CLR_STATS (self clearing)
//                             (every write to CTRL sets ENABLE from bit 0: write 0x3 / 0x5 to soft reset /
//                             clear statistics while staying enabled)
//   0x0C FORMAT          RW   [5:0] SLOT_WIDTH, [11:6] DATA_WIDTH, [15:12] NUM_SLOTS-1,
//                             [17:16] DATA_DELAY, [18] FSYNC_POL, [19] FSYNC_MODE (master only),
//                             [20] BCLK_EDGE (0=rising, 1=falling sampling edge)
//   0x10 FRAME_LEN       RW   [15:0] FRAME_LEN (BCLKs per frame), [31:16] FSYNC_WIDTH (master only)
//   0x14 BCLK_TIMEOUT    RW   [15:0] aclk cycles without BCLK heartbeat before "BCLK lost" (0=off)
//   0x18 STATUS          RO   [0] RUNNING [1] BCLK_PRESENT [2] FSYNC_LOCKED [3] CFG_ERR [4] OVERFLOW(sticky)
//   0x1C FRAME_COUNT     RO   frames started since enable (frame counter of the last frame)
//   0x20 OVERFLOW_COUNT  RO   frames dropped because the FIFO was full (saturating)
//   0x24 SYNC_ERR_COUNT  RO   frame timing errors (slave only, always 0 in the master)
//   0x28 BCLK_LOSS_COUNT RO   number of BCLK loss events (saturating)
//   0x2C IRQ_STATUS      RW1C [0] OVERFLOW [1] SYNC_ERR [2] BCLK_LOSS
//   0x30 IRQ_ENABLE      RW   same bit layout as IRQ_STATUS
//
// Notes
//   * Reads of unmapped addresses return 0 with OKAY, writes to read-only or
//     unmapped addresses are ignored with OKAY.
//   * FORMAT / FRAME_LEN / BCLK_TIMEOUT written while ENABLE=1 are accepted but
//     only reach the datapath after ENABLE has been cleared (shadow copy
//     "*_act" follows the registers only while ENABLE=0).
//   * Invalid settings raise CFG_ERR and keep the datapath disabled.
//==============================================================================
module tdm_rx_slave_regs #(
    parameter C_ADDR_W    = 7,
    parameter NUM_LANES   = 1,
    parameter MAX_SLOTS   = 16,
    parameter FIFO_DEPTH  = 512,
    parameter IS_MASTER   = 0,
    parameter TIMEOUT_DEF = 10000
)(
    input  wire                  aclk,
    input  wire                  aresetn,

    // AXI4-Lite slave
    input  wire [C_ADDR_W-1:0]   s_axi_awaddr,
    input  wire                  s_axi_awvalid,
    output wire                  s_axi_awready,
    input  wire [31:0]           s_axi_wdata,
    input  wire [3:0]            s_axi_wstrb,
    input  wire                  s_axi_wvalid,
    output wire                  s_axi_wready,
    output wire [1:0]            s_axi_bresp,
    output reg                   s_axi_bvalid,
    input  wire                  s_axi_bready,
    input  wire [C_ADDR_W-1:0]   s_axi_araddr,
    input  wire                  s_axi_arvalid,
    output wire                  s_axi_arready,
    output reg  [31:0]           s_axi_rdata,
    output wire [1:0]            s_axi_rresp,
    output reg                   s_axi_rvalid,
    input  wire                  s_axi_rready,

    // Status from the datapath (aclk domain)
    input  wire                  running_s,
    input  wire                  locked_s,
    input  wire                  hb_s,          // BCLK heartbeat (toggles while BCLK runs)
    input  wire [31:0]           fcnt_s,
    input  wire                  ovf_pulse,
    input  wire                  sync_pulse,

    // Configuration to the datapath (stable while enabled)
    output wire                  enable_eff,
    output reg  [20:0]           fmt_act,
    output reg  [15:0]           flen_act,
    output reg  [15:0]           fwid_act,
    output wire                  soft_level,    // high while a soft reset is active
    output wire                  irq
);

    localparam [20:0] FMT_DEF = (21'd32) | (21'd32 << 6) | (21'd7 << 12) | (21'd1 << 16);
    localparam [20:0] FMT_MSK = IS_MASTER ? 21'h1FFFFF : 21'h17FFFF;   // slave: no FSYNC_MODE
    localparam [15:0] FWID_DEF = IS_MASTER ? 16'd1 : 16'd0;
    localparam [15:0] FIFO_CLAMP = (FIFO_DEPTH > 65535) ? 16'hFFFF : FIFO_DEPTH;

    // Register indices (offset / 4)
    localparam R_ID = 0, R_CAPS = 1, R_CTRL = 2, R_FMT = 3, R_FLEN = 4, R_TOUT = 5,
               R_STAT = 6, R_FCNT = 7, R_OVF = 8, R_SYNC = 9, R_LOSS = 10,
               R_IRQS = 11, R_IRQE = 12;

    //--------------------------------------------------------------------------
    // AXI4-Lite handshakes. AW and W are accepted in the same cycle and only
    // when no write response is pending; reads likewise. This keeps the slave
    // trivially legal: at most one outstanding transaction per direction.
    //--------------------------------------------------------------------------
    wire wr_go = s_axi_awvalid & s_axi_wvalid & ~s_axi_bvalid;
    wire rd_go = s_axi_arvalid & ~s_axi_rvalid;
    assign s_axi_awready = wr_go;
    assign s_axi_wready  = wr_go;
    assign s_axi_arready = rd_go;
    assign s_axi_bresp   = 2'b00;      // OKAY
    assign s_axi_rresp   = 2'b00;      // OKAY

    wire [C_ADDR_W-3:0] waddr = s_axi_awaddr[C_ADDR_W-1:2];
    wire [C_ADDR_W-3:0] raddr = s_axi_araddr[C_ADDR_W-1:2];

    // Byte-strobe merge helper
    function [31:0] mrg;
        input [31:0] oldv;
        input [31:0] newv;
        input [3:0]  st;
        begin
            mrg[7:0]   = st[0] ? newv[7:0]   : oldv[7:0];
            mrg[15:8]  = st[1] ? newv[15:8]  : oldv[15:8];
            mrg[23:16] = st[2] ? newv[23:16] : oldv[23:16];
            mrg[31:24] = st[3] ? newv[31:24] : oldv[31:24];
        end
    endfunction

    //--------------------------------------------------------------------------
    // Registers
    //--------------------------------------------------------------------------
    reg         enable_r;
    reg  [20:0] fmt_r;
    reg  [15:0] flen_r, fwid_r, tout_r;
    reg  [2:0]  irq_st, irq_en;
    reg  [31:0] ovf_cnt, sync_cnt, loss_cnt;
    reg         ovf_sticky;
    reg  [3:0]  soft_cnt;                 // soft reset stretch counter
    assign soft_level = (soft_cnt != 4'd0);

    // CTRL write decode. SOFT_RESET also clears the statistics; the clearing is
    // held for the whole stretch (soft_level) so late events do not survive.
    wire ctrl_wr  = wr_go && (waddr == R_CTRL) && s_axi_wstrb[0];
    wire soft_req = ctrl_wr && s_axi_wdata[1];
    wire clr_now  = (ctrl_wr && (s_axi_wdata[2] | s_axi_wdata[1])) | soft_level;

    //--------------------------------------------------------------------------
    // Configuration validity (computed from the shadow copy that the datapath
    // actually uses). Invalid settings keep the datapath disabled.
    //--------------------------------------------------------------------------
    wire [5:0]  c_sw   = fmt_act[5:0];
    wire [5:0]  c_dw   = fmt_act[11:6];
    wire [4:0]  c_ns   = {1'b0, fmt_act[15:12]} + 5'd1;
    wire        c_mode = fmt_act[19];
    wire [9:0]  c_prod = c_ns * c_sw;                       // minimum bits per frame
    wire cfg_bad_common = (c_sw < 6'd8) | (c_sw > 6'd32) | (c_dw < 6'd8) | (c_dw > c_sw) |
                          (c_ns < 5'd2) | (c_ns > MAX_SLOTS);
    wire cfg_bad_mst    = ({6'd0, flen_act} < {6'd0, c_prod}) |        // frame shorter than slots
                          (!c_mode && ((fwid_act == 16'd0) || (fwid_act >= flen_act)));
    wire cfg_bad_slv    = (flen_act != 16'd0) && ({6'd0, flen_act} < {6'd0, c_prod});
    wire cfg_err = cfg_bad_common | (IS_MASTER ? cfg_bad_mst : cfg_bad_slv);
    assign enable_eff = enable_r & ~cfg_err;

    //--------------------------------------------------------------------------
    // BCLK heartbeat monitor: the datapath toggles hb every 16 BCLKs. If no
    // toggle is seen for BCLK_TIMEOUT aclk cycles, BCLK is declared lost.
    //--------------------------------------------------------------------------
    reg        hb_d, present;
    reg [15:0] to_cnt;
    wire hb_chg  = hb_s ^ hb_d;
    wire loss_ev = present & ~hb_chg & (tout_r != 16'd0) & (to_cnt >= tout_r);

    always @(posedge aclk) begin
        if (!aresetn) begin
            hb_d <= 1'b0;  present <= 1'b0;  to_cnt <= 16'd0;
        end else begin
            hb_d <= hb_s;
            if (hb_chg) begin
                to_cnt  <= 16'd0;
                present <= 1'b1;
            end else begin
                if (to_cnt != 16'hFFFF) to_cnt <= to_cnt + 16'd1;
                if (loss_ev) present <= 1'b0;
            end
        end
    end

    //--------------------------------------------------------------------------
    // Write path, soft reset, statistics, interrupt status
    //--------------------------------------------------------------------------
    reg [31:0] tmp;
    always @(posedge aclk) begin
        if (!aresetn) begin
            enable_r <= 1'b0;   fmt_r <= FMT_DEF;  flen_r <= 16'd256;
            fwid_r <= FWID_DEF; tout_r <= TIMEOUT_DEF[15:0];
            irq_st <= 3'd0;     irq_en <= 3'd0;
            ovf_cnt <= 32'd0;   sync_cnt <= 32'd0;  loss_cnt <= 32'd0;
            ovf_sticky <= 1'b0; soft_cnt <= 4'd0;
            fmt_act <= FMT_DEF; flen_act <= 16'd256; fwid_act <= FWID_DEF;
            s_axi_bvalid <= 1'b0;
        end else begin
            // Write response
            if (wr_go)                          s_axi_bvalid <= 1'b1;
            else if (s_axi_bready)              s_axi_bvalid <= 1'b0;

            // Soft reset stretch: lets the async reset reach the bclk domain
            if (soft_req)                       soft_cnt <= 4'd8;
            else if (soft_cnt != 4'd0)          soft_cnt <= soft_cnt - 4'd1;

            // Shadow copy of the configuration follows the registers only
            // while the module is disabled (changes take effect on re-enable).
            if (!enable_r) begin
                fmt_act <= fmt_r;  flen_act <= flen_r;  fwid_act <= fwid_r;
            end

            // Register writes
            if (wr_go) begin
                case (waddr)
                    R_CTRL: if (s_axi_wstrb[0]) begin
                                // ENABLE and the configuration survive a soft reset;
                                // only the datapath state and statistics are reset.
                                enable_r <= s_axi_wdata[0];
                            end
                    R_FMT:  begin tmp = mrg({11'd0, fmt_r}, s_axi_wdata, s_axi_wstrb);
                                  fmt_r <= tmp[20:0] & FMT_MSK; end
                    R_FLEN: begin tmp = mrg({fwid_r, flen_r}, s_axi_wdata, s_axi_wstrb);
                                  flen_r <= tmp[15:0];
                                  fwid_r <= IS_MASTER ? tmp[31:16] : 16'd0; end
                    R_TOUT: begin tmp = mrg({16'd0, tout_r}, s_axi_wdata, s_axi_wstrb);
                                  tout_r <= tmp[15:0]; end
                    R_IRQE: begin tmp = mrg({29'd0, irq_en}, s_axi_wdata, s_axi_wstrb);
                                  irq_en <= tmp[2:0]; end
                    default: ;                       // RO / unmapped: ignored
                endcase
            end

            // Statistics. clr_now has lower priority than new events so that a
            // simultaneous event is not lost.
            if (clr_now) begin
                ovf_cnt <= 32'd0;  sync_cnt <= 32'd0;  loss_cnt <= 32'd0;  ovf_sticky <= 1'b0;
            end
            if (ovf_pulse) begin
                if (ovf_cnt != 32'hFFFFFFFF) ovf_cnt <= ovf_cnt + 32'd1;
                ovf_sticky <= 1'b1;
            end
            if (sync_pulse && (IS_MASTER == 0))
                if (sync_cnt != 32'hFFFFFFFF) sync_cnt <= sync_cnt + 32'd1;
            if (loss_ev)
                if (loss_cnt != 32'hFFFFFFFF) loss_cnt <= loss_cnt + 32'd1;

            // IRQ_STATUS: write-1-to-clear, events (set) have priority
            if (wr_go && (waddr == R_IRQS) && s_axi_wstrb[0])
                irq_st <= irq_st & ~s_axi_wdata[2:0];
            if (ovf_pulse)                              irq_st[0] <= 1'b1;
            if (sync_pulse && (IS_MASTER == 0))         irq_st[1] <= 1'b1;
            if (loss_ev)                                irq_st[2] <= 1'b1;
            if (soft_level)                             irq_st    <= 3'd0;
        end
    end

    assign irq = |(irq_st & irq_en);

    //--------------------------------------------------------------------------
    // Read path (registered data, held until accepted)
    //--------------------------------------------------------------------------
    always @(posedge aclk) begin
        if (!aresetn) begin
            s_axi_rvalid <= 1'b0;
            s_axi_rdata  <= 32'd0;
        end else begin
            if (rd_go) begin
                s_axi_rvalid <= 1'b1;
                case (raddr)
                    R_ID:   s_axi_rdata <= {16'h5444, (IS_MASTER ? 8'h02 : 8'h01), 8'h01};
                    R_CAPS: s_axi_rdata <= {FIFO_CLAMP, 4'd0, MAX_SLOTS[7:0], NUM_LANES[3:0]};
                    R_CTRL: s_axi_rdata <= {31'd0, enable_r};      // self-clearing bits read 0
                    R_FMT:  s_axi_rdata <= {11'd0, fmt_r};
                    R_FLEN: s_axi_rdata <= {fwid_r, flen_r};
                    R_TOUT: s_axi_rdata <= {16'd0, tout_r};
                    R_STAT: s_axi_rdata <= {27'd0, ovf_sticky, cfg_err, locked_s & present,
                                            present, running_s};
                    R_FCNT: s_axi_rdata <= fcnt_s;
                    R_OVF:  s_axi_rdata <= ovf_cnt;
                    R_SYNC: s_axi_rdata <= sync_cnt;
                    R_LOSS: s_axi_rdata <= loss_cnt;
                    R_IRQS: s_axi_rdata <= {29'd0, irq_st};
                    R_IRQE: s_axi_rdata <= {29'd0, irq_en};
                    default: s_axi_rdata <= 32'd0;                 // unmapped
                endcase
            end else if (s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end
endmodule

//==============================================================================
// tdm_rx_slave_core  --  BCLK-domain deserializer and frame logic
//------------------------------------------------------------------------------
// Clock domain : bclk (everything in this module)
//
// What it does
//   * Takes a "frame start" pulse (fstart) and the sampled serial data lanes
//     (sd_s) and rebuilds the TDM slots.
//   * Slot data is MSB first. Only the first DATA_WIDTH bits of each slot are
//     kept; the remaining (SLOT_WIDTH - DATA_WIDTH) bits are ignored.
//     The kept bits are stored MSB-ALIGNED in a 32-bit word (the unused low
//     bits are zero) so software always sees full-scale 32-bit samples.
//   * One FIFO entry is written per completed slot (all lanes together).
//   * Frame level decisions are taken at the data-phase frame start (bstart):
//       - frame counter, frame-aligned enable/disable
//       - whole-frame drop when the FIFO cannot take a complete frame
//       - sync-error detection (slave only) and padding of truncated frames
//
// Timing convention
//   fstart is high in the cycle in which the FSYNC active edge is first visible
//   in the registered (sampled) domain. sd_s in that same cycle holds the data
//   bit sampled on the same BCLK edge. DATA_DELAY BCLKs later the first (MSB)
//   data bit of slot 0 is visible. DATA_DELAY=0 is left-justified/DSP style,
//   DATA_DELAY=1 is I2S style. A small shift register (fp) implements this
//   delay, so the data path never has to be re-aligned when frames are back to
//   back and the last bits of a frame overlap the next FSYNC edge.
//
// FIFO entry layout (W = 32*NUM_LANES + 38 bits)
//   [32*L-1 : 0]        lane data, lane l at [32*l +: 32], MSB aligned
//   [32*L+31 : 32*L]    frame counter (first frame after enable = 1)
//   [32*L+35 : 32*L+32] slot index
//   [32*L+36]           error flag (frame affected by a sync error)
//   [32*L+37]           last slot of frame (becomes TLAST)
//==============================================================================
module tdm_rx_slave_core #(
    parameter NUM_LANES  = 1,     // number of serial data lanes
    parameter MAX_SLOTS  = 16,    // compile-time maximum slots per frame
    parameter FIFO_DEPTH = 512,   // depth of the CDC FIFO (entries)
    parameter CNT_W      = 10,    // width of the FIFO write data count
    parameter IS_MASTER  = 0      // 1: sync errors can never happen (own timing)
)(
    input  wire                         bclk,
    input  wire                         rst_n,         // active low, bclk domain

    // Static configuration (already synchronized into the bclk domain)
    input  wire                         enable_s,      // enable, frame aligned here
    input  wire [5:0]                   slot_width,    // bits per slot (8..32)
    input  wire [5:0]                   data_width,    // used bits per slot (8..slot_width)
    input  wire [4:0]                   num_slots,     // slots per frame (2..MAX_SLOTS)
    input  wire [1:0]                   data_delay,    // BCLKs between FSYNC and MSB
    input  wire [15:0]                  frame_len_chk, // expected BCLKs per frame, 0=off

    // Frame start and data from the input sampling stage
    input  wire                         fstart,        // frame start pulse (before delay)
    input  wire [NUM_LANES-1:0]         sd_s,          // sampled serial data

    // Write side of the CDC FIFO
    output reg                          fifo_wr,
    output reg  [32*NUM_LANES+37:0]     fifo_din,
    input  wire                         fifo_busy,     // FIFO in reset
    input  wire [CNT_W-1:0]             fifo_wr_count, // FIFO fill level (write side)

    // Status / events to the register file (still bclk domain)
    output reg                          running,       // a frame has been admitted, not yet stopped
    output reg                          locked,        // frames arriving with consistent timing
    output reg  [31:0]                  fcnt,          // frame counter
    output reg                          ovf_ev,        // pulse: a frame was dropped (FIFO full)
    output reg                          sync_ev        // pulse: sync error
);

    localparam W = 32*NUM_LANES + 38;

    //--------------------------------------------------------------------------
    // Data delay: delay the frame start by DATA_DELAY BCLKs to get the strobe
    // (bstart) for the first data bit. fp[0] is fstart delayed by one cycle etc.
    //--------------------------------------------------------------------------
    reg  [2:0] fp;
    reg        bstart;
    always @* begin
        case (data_delay)
            2'd0:    bstart = fstart;
            2'd1:    bstart = fp[0];
            2'd2:    bstart = fp[1];
            default: bstart = fp[2];
        endcase
    end

    //--------------------------------------------------------------------------
    // Deserializer state
    //   in_frame : a frame is being received (cleared when the last slot is done)
    //   slot_idx : slot currently being received
    //   bit_idx  : bit position inside the current slot
    //   wordreg  : bits collected so far for each lane (MSB aligned)
    //--------------------------------------------------------------------------
    reg                       in_frame;
    reg  [3:0]                slot_idx;
    reg  [5:0]                bit_idx;
    reg  [32*NUM_LANES-1:0]   wordreg;

    // Effective position of THIS cycle's data bit. At bstart the position is
    // forced to slot 0 / bit 0, overriding whatever the counters held (this is
    // what makes a too-early FSYNC truncate the previous frame cleanly).
    wire [5:0] e_bit  = bstart ? 6'd0 : bit_idx;
    wire [3:0] e_slot = bstart ? 4'd0 : slot_idx;
    wire       take   = bstart | in_frame;                    // this cycle carries a data bit

    // Insert the current bit into the word of every lane. Bit k of a slot goes to
    // word bit (31-k), so the first (MSB) bit lands in bit 31: MSB alignment.
    // Bits beyond DATA_WIDTH are not stored.
    reg [32*NUM_LANES-1:0] word_next;
    reg [31:0]             wtmp;
    integer                li;
    always @* begin
        for (li = 0; li < NUM_LANES; li = li + 1) begin
            wtmp = (e_bit == 6'd0) ? 32'd0 : wordreg[32*li +: 32];
            if (e_bit < data_width)
                wtmp[5'd31 - e_bit[4:0]] = sd_s[li];
            word_next[32*li +: 32] = wtmp;
        end
    end

    wire slot_end  = take & (e_bit == (slot_width - 6'd1));    // last bit of a slot
    wire last_slot = ({1'b0, e_slot} == (num_slots - 5'd1));   // last slot of frame

    //--------------------------------------------------------------------------
    // Frame level state
    //--------------------------------------------------------------------------
    reg        cur_drop;      // current frame is not written to the FIFO
    reg        cur_err;       // current frame carries the error flag
    reg [15:0] per_cnt;       // BCLKs since the previous bstart (saturating)
    reg        pad_active;    // zero-padding a truncated frame
    reg [3:0]  pad_slot;      // next slot to pad
    reg [31:0] pad_fc;        // frame counter of the frame being padded

    // Period check (slave): compare measured frame period with FRAME_LEN.
    wire len_bad  = (frame_len_chk != 16'd0) && (per_cnt != frame_len_chk);
    // Sync error: the new frame start arrived while the previous frame was still
    // incomplete (too early), or the period differs from FRAME_LEN. Only valid
    // when a previous frame start exists (running) and the module is enabled.
    wire sync_bad = (IS_MASTER == 0) & enable_s & running & (in_frame | len_bad);
    // A truncated frame that was already (partly) written must be completed.
    wire pad_need = in_frame & ~cur_drop;
    // Free space check: a whole frame (+4 entries margin for the lagging
    // wr_data_count) must fit, otherwise the frame is dropped as a whole.
    wire [CNT_W+1:0] need = fifo_wr_count + num_slots + 4;
    wire space_ok = (need <= FIFO_DEPTH);

    // FIFO entries for a normal slot and for a padding slot
    wire [W-1:0] main_din = {last_slot, cur_err, e_slot, fcnt, word_next};
    wire         pad_last = ({1'b0, pad_slot} == (num_slots - 5'd1));
    wire [W-1:0] pad_din  = {pad_last, 1'b1, pad_slot, pad_fc, {(32*NUM_LANES){1'b0}}};

    always @(posedge bclk) begin
        if (!rst_n) begin
            fp <= 3'd0;  in_frame <= 1'b0;  slot_idx <= 4'd0;  bit_idx <= 6'd0;
            wordreg <= {(32*NUM_LANES){1'b0}};
            cur_drop <= 1'b1;  cur_err <= 1'b0;  per_cnt <= 16'd1;
            pad_active <= 1'b0;  pad_slot <= 4'd0;  pad_fc <= 32'd0;
            fifo_wr <= 1'b0;  fifo_din <= {W{1'b0}};
            running <= 1'b0;  locked <= 1'b0;  fcnt <= 32'd0;
            ovf_ev <= 1'b0;  sync_ev <= 1'b0;
        end else begin
            // One-cycle pulses default to 0
            ovf_ev  <= 1'b0;
            sync_ev <= 1'b0;
            fifo_wr <= 1'b0;
            fp      <= {fp[1:0], fstart};

            // Frame period counter, restarted at every bstart
            if (bstart)                     per_cnt <= 16'd1;
            else if (per_cnt != 16'hFFFF)   per_cnt <= per_cnt + 16'd1;

            // ---- Deserializer ------------------------------------------------
            if (take) begin
                wordreg <= word_next;
                if (slot_end) begin
                    bit_idx <= 6'd0;
                    if (last_slot) begin            // frame complete
                        in_frame <= 1'b0;
                        slot_idx <= 4'd0;
                    end else begin                  // next slot
                        in_frame <= 1'b1;
                        slot_idx <= e_slot + 4'd1;
                    end
                end else begin                      // next bit of this slot
                    in_frame <= 1'b1;
                    bit_idx  <= e_bit + 6'd1;
                    slot_idx <= e_slot;
                end
            end

            // ---- FIFO writes -------------------------------------------------
            // Padding has priority; it can never coincide with a normal write
            // because the frame started during padding is always dropped.
            if (pad_active) begin
                fifo_wr  <= 1'b1;
                fifo_din <= pad_din;
                if (pad_last) pad_active <= 1'b0;
                else          pad_slot   <= pad_slot + 4'd1;
            end else if (slot_end && !cur_drop) begin
                fifo_wr  <= 1'b1;
                fifo_din <= main_din;
            end

            // ---- Disable handling --------------------------------------------
            // Frame aligned stop: once disabled and the current frame is
            // finished, the module is no longer "running".
            if (!enable_s) locked <= 1'b0;
            if (!enable_s && !in_frame && !pad_active) running <= 1'b0;

            // ---- Frame start decisions ---------------------------------------
            if (bstart) begin
                sync_ev  <= sync_bad;
                cur_err  <= sync_bad;
                // Overflow only counts when we would really have streamed it
                ovf_ev   <= enable_s & ~pad_need & ~pad_active & ~fifo_busy & ~space_ok;
                // Drop the frame when disabled, while padding, in FIFO reset or
                // when there is no room for a whole frame.
                cur_drop <= ~enable_s | pad_need | pad_active | fifo_busy | ~space_ok;
                if (pad_need) begin                 // complete the truncated frame
                    pad_active <= 1'b1;
                    pad_slot   <= slot_idx;
                    pad_fc     <= fcnt;
                end
                // Frame counter: first frame after enable is 1. Dropped frames
                // still count, so gaps in the counter reveal lost frames.
                if (enable_s) begin
                    fcnt    <= running ? (fcnt + 32'd1) : 32'd1;
                    running <= 1'b1;
                end else begin
                    running <= 1'b0;
                end
                locked <= enable_s & running & ~sync_bad;
            end
        end
    end
endmodule
