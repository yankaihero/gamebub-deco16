`timescale 1ns / 1ps
`include "jtframe_defines.vh"

module deco16_gamebub_top (
  input  logic               clock,
  input  logic               reset,
  input  logic               clocks_clockIn50M,
  output logic               clocks_clockOutSystem,
  output logic               clocks_clockOutDisplay,
  output logic               clocks_clockOutSpi,
  output logic               clocks_locked,
  output logic        [4:0]  video_data_r,
  output logic        [4:0]  video_data_g,
  output logic        [4:0]  video_data_b,
  output logic               video_dataEnable,
  output logic               video_vblank,
  output logic               video_hblank,
  input  logic               host_mem_enable,
  input  logic               host_mem_write,
  output logic               host_mem_done,
  input  logic        [31:0] host_mem_address,
  output logic        [31:0] host_mem_dataRead,
  input  logic        [31:0] host_mem_dataWrite,
  input  logic               host_commandHost_request,
  output logic               host_commandHost_busy,
  output logic               host_commandHost_done,
  output logic               host_commandHost_error,
  output logic               host_commandCore_request,
  input  logic               host_commandCore_busy,
  input  logic               host_commandCore_done,
  input  logic               host_commandCore_error,
  output logic signed [15:0] audio_left,
  output logic signed [15:0] audio_right,
  input  logic               input_buttons_a,
  input  logic               input_buttons_b,
  input  logic               input_buttons_x,
  input  logic               input_buttons_y,
  input  logic               input_buttons_up,
  input  logic               input_buttons_down,
  input  logic               input_buttons_left,
  input  logic               input_buttons_right,
  input  logic               input_buttons_l,
  input  logic               input_buttons_r,
  input  logic               input_buttons_start,
  input  logic               input_buttons_select,
  output logic               sdram_clock,
  output logic        [1:0]  sdram_cke,
  output logic        [1:0]  sdram_cs,
  output logic               sdram_ras,
  output logic               sdram_cas,
  output logic               sdram_we,
  output logic        [1:0]  sdram_dqm,
  output logic        [1:0]  sdram_bank,
  output logic        [12:0] sdram_address,
  input  logic        [15:0] sdram_dataIn,
  output logic        [15:0] sdram_dataOut,
  output logic               sdram_dataDir,
  output logic               sram_ceN,
  output logic               sram_weN,
  output logic               sram_oeN,
  output logic        [1:0]  sram_writeMaskN,
  output logic        [17:0] sram_address,
  input  logic        [15:0] sram_dataIn,
  output logic        [15:0] sram_dataOut,
  output logic               sram_dataDir
);

  // 50MHz -> VCO=962.5MHz -> 96.25 / 48.125 / 33.19 / 192.5 / 24.0625 / 48.125(-90deg)
  wire clk_fb, clk_96_raw, clk_48_raw, clk_33_raw, clk_192_raw, clk_24_raw, clk_sdram_raw;
  wire pll_locked;

  MMCME2_BASE #(
    .BANDWIDTH("OPTIMIZED"),
    .CLKFBOUT_MULT_F(19.250),
    .CLKIN1_PERIOD(20.0),
    .CLKOUT0_DIVIDE_F(10.0),
    .CLKOUT1_DIVIDE(20),
    .CLKOUT2_DIVIDE(29),
    .CLKOUT3_DIVIDE(5),
    .CLKOUT4_DIVIDE(40),
    .CLKOUT5_DIVIDE(20),
    .CLKOUT5_PHASE(-90.0),
    .DIVCLK_DIVIDE(1)
  ) u_mmcm (
    .CLKOUT0(clk_96_raw),
    .CLKOUT1(clk_48_raw),
    .CLKOUT2(clk_33_raw),
    .CLKOUT3(clk_192_raw),
    .CLKOUT4(clk_24_raw),
    .CLKOUT5(clk_sdram_raw),
    .CLKFBOUT(clk_fb),
    .LOCKED(pll_locked),
    .CLKIN1(clocks_clockIn50M),
    .PWRDWN(1'b0),
    .RST(1'b0),
    .CLKFBIN(clk_fb)
  );

  wire clk96, clk48, clk24;
  BUFG bufg_96    (.I(clk_96_raw),    .O(clk96));
  BUFG bufg_48    (.I(clk_48_raw),    .O(clk48));
  BUFG bufg_dpi   (.I(clk_33_raw),    .O(clocks_clockOutDisplay));
  BUFG bufg_spi   (.I(clk_192_raw),   .O(clocks_clockOutSpi));
  BUFG bufg_24    (.I(clk_24_raw),    .O(clk24));
  BUFG bufg_sdram (.I(clk_sdram_raw), .O(sdram_clock));

  assign clocks_clockOutSystem = clk48;
  assign clocks_locked         = pll_locked;

  reg [3:0] rst96_sr = 4'hF, rst48_sr = 4'hF, rst24_sr = 4'hF;
  always @(posedge clk96) rst96_sr <= {rst96_sr[2:0], reset | ~pll_locked};
  always @(posedge clk48) rst48_sr <= {rst48_sr[2:0], reset | ~pll_locked};
  always @(posedge clk24) rst24_sr <= {rst24_sr[2:0], reset | ~pll_locked};
  wire rst96 = rst96_sr[3];
  wire rst48 = rst48_sr[3];
  wire rst24 = rst24_sr[3];

  // HostV0 & ROM 32->8 拆包状态机（全在 clk48 下运行）
  reg        core_running  = 1'b0;
  reg [31:0] dipsw_reg     = 32'hFFFF_FFFF;
  reg [31:0] status_reg    = 32'h0;
  reg [25:0] ioctl_addr_r  = 26'd0;
  reg [7:0]  ioctl_dout_r  = 8'd0;
  reg        ioctl_wr_r    = 1'b0;
  reg        ioctl_rom_r   = 1'b0;
  reg        mem_done_r    = 1'b0;
  reg [31:0] mem_rdata_r   = 32'd0;
  reg [2:0]  host_status_r = 3'd2;
  reg [31:0] cmd_mem [0:15];
  reg [31:0] user_reg_0    = 32'd0;
  reg [31:0] user_reg_2000 = 32'd0;

  reg [1:0]  cmd_state     = 2'd0;
  reg        cmd_busy_r    = 1'b0;
  reg        cmd_done_r    = 1'b0;
  reg        cmd_err_r     = 1'b0;
  integer    ci;

  reg [1:0]  u_state       = 2'd0;
  reg [1:0]  u_byte        = 2'd0;
  reg [1:0]  u_wait        = 2'd0;
  reg [23:0] unpack_addr   = 24'd0;
  reg [31:0] unpack_data   = 32'd0;
  wire       prog_we;

  always @(posedge clk48) begin
    if (rst48) begin
      core_running  <= 1'b0;
      host_status_r <= 3'd2;
      ioctl_rom_r   <= 1'b0;
      ioctl_wr_r    <= 1'b0;
      mem_done_r    <= 1'b0;
      cmd_state     <= 2'd0;
      cmd_busy_r    <= 1'b0;
      cmd_done_r    <= 1'b0;
      cmd_err_r     <= 1'b0;
      u_state       <= 2'd0;
      u_byte        <= 2'd0;
      u_wait        <= 2'd0;
      user_reg_0    <= 32'd0;
      user_reg_2000 <= 32'd0;
      for (ci = 0; ci < 16; ci = ci + 1) cmd_mem[ci] <= 32'd0;
    end else begin
      mem_done_r <= 1'b0;
      ioctl_wr_r <= 1'b0;

      if (u_state != 2'd0) begin
        case (u_state)
          2'd1: begin
            ioctl_addr_r <= {2'd0, unpack_addr} + {24'd0, u_byte};
            case (u_byte)
              2'd0: ioctl_dout_r <= unpack_data[7:0];
              2'd1: ioctl_dout_r <= unpack_data[15:8];
              2'd2: ioctl_dout_r <= unpack_data[23:16];
              2'd3: ioctl_dout_r <= unpack_data[31:24];
            endcase
            ioctl_wr_r <= 1'b1;
            u_wait     <= 2'd2;
            u_state    <= 2'd2;
          end
          2'd2: begin
            if (u_wait != 2'd0) u_wait <= u_wait - 2'd1;
            else u_state <= 2'd3;
          end
          2'd3: begin
            if (!prog_we) begin
              if (u_byte == 2'd3) begin
                mem_done_r <= 1'b1;
                u_state    <= 2'd0;
              end else begin
                u_byte  <= u_byte + 2'd1;
                u_state <= 2'd1;
              end
            end
          end
        endcase
      end else if (host_mem_enable && !mem_done_r) begin
        if (host_mem_write) begin
          if (host_mem_address[31:28] == 4'h1) begin
            ioctl_rom_r <= 1'b1;
            unpack_addr <= host_mem_address[23:0];
            unpack_data <= host_mem_dataWrite;
            u_byte      <= 2'd0;
            u_state     <= 2'd1;
          end else if (host_mem_address[31:12] == 20'hF0000) begin
            mem_done_r <= 1'b1;
            cmd_mem[host_mem_address[5:2]] <= host_mem_dataWrite;
          end else begin
            mem_done_r <= 1'b1;
            if (host_mem_address[15:0] == 16'h0000) begin
              user_reg_0 <= host_mem_dataWrite;
              status_reg <= host_mem_dataWrite;
            end else if (host_mem_address[15:0] == 16'h2000) begin
              user_reg_2000 <= host_mem_dataWrite;
              if (host_mem_dataWrite[0]) core_running <= 1'b0;
            end else if (host_mem_address[7:0] == 8'h08) begin
              dipsw_reg <= host_mem_dataWrite;
            end else if (host_mem_address[7:0] == 8'h0C) begin
              status_reg <= host_mem_dataWrite;
            end
          end
        end else begin
          mem_done_r <= 1'b1;
          if (host_mem_address[31:12] == 20'hF0000)     mem_rdata_r <= cmd_mem[host_mem_address[5:2]];
          else if (host_mem_address[15:0] == 16'h0000)  mem_rdata_r <= user_reg_0;
          else if (host_mem_address[15:0] == 16'h2000)  mem_rdata_r <= user_reg_2000;
          else if (host_mem_address[7:0]  == 8'h08)     mem_rdata_r <= dipsw_reg;
          else                                          mem_rdata_r <= {29'd0, host_status_r};
        end
      end

      case (cmd_state)
        2'd0: begin
          cmd_busy_r <= 1'b0; cmd_done_r <= 1'b0; cmd_err_r <= 1'b0;
          if (host_commandHost_request) begin cmd_busy_r <= 1'b1; cmd_state <= 2'd1; end
        end
        2'd1: begin
          case (cmd_mem[0][15:0])
            16'h0000: cmd_mem[0] <= {29'd0, host_status_r};
            16'h0100: begin ioctl_rom_r <= 1'b0; core_running <= 1'b1; host_status_r <= 3'd4; end
            16'h0101: begin core_running <= 1'b0; host_status_r <= 3'd3; end
            16'h0102: begin ioctl_rom_r <= 1'b0; core_running <= 1'b0; host_status_r <= 3'd3; end
            16'h0300: ioctl_rom_r <= 1'b1;
            16'h0301: ioctl_rom_r <= 1'b0;
            16'h0302: cmd_mem[0] <= 32'd0;
            default: ;
          endcase
          cmd_busy_r <= 1'b0; cmd_done_r <= 1'b1; cmd_state <= 2'd2;
        end
        2'd2: begin
          if (!host_commandHost_request) begin cmd_done_r <= 1'b0; cmd_state <= 2'd0; end
        end
        default: cmd_state <= 2'd0;
      endcase
    end
  end

  assign host_mem_done            = mem_done_r;
  assign host_mem_dataRead        = mem_rdata_r;
  assign host_commandHost_busy    = cmd_busy_r;
  assign host_commandHost_done    = cmd_done_r;
  assign host_commandHost_error   = cmd_err_r;
  assign host_commandCore_request = 1'b0;

  assign sram_ceN = 1'b1; assign sram_weN = 1'b1; assign sram_oeN = 1'b1;
  assign sram_writeMaskN = 2'b11; assign sram_address = 18'd0;
  assign sram_dataOut = 16'd0; assign sram_dataDir = 1'b0;

  // 48MHz -> 12MHz (pxl2_cen) & 6MHz (pxl_cen)
  reg [2:0] cen_cnt = 3'd0;
  always @(posedge clk48) begin
    if (rst48) cen_cnt <= 3'd0;
    else       cen_cnt <= cen_cnt + 3'd1;
  end
  wire pxl2_cen = (cen_cnt[1:0] == 2'd3);
  wire pxl_cen  = (cen_cnt == 3'd7);

  wire [7:0]  game_r, game_g, game_b;
  wire        LHBL, LVBL, HS, VS;
  wire        dwnld_busy;
  wire signed [15:0] game_snd;

  wire [21:0] ba0_addr, ba1_addr, ba2_addr, ba3_addr;
  wire [3:0]  ba_rd, ba_wr, ba_dst, ba_dok, ba_rdy, ba_ack;
  wire [15:0] ba0_din, ba1_din, ba2_din, ba3_din;
  wire [1:0]  ba0_dsn, ba1_dsn, ba2_dsn, ba3_dsn;
  wire [15:0] prog_data;
  wire        prog_rdy, prog_ack, prog_dst, prog_dok, prog_rd;
  wire [1:0]  prog_ba, prog_mask;
  wire [21:0] prog_addr;
  wire [15:0] sdram_rdata;

  // JTFRAME_JOY_RLDU=1: {Btn3, Btn2, Btn1, Up, Down, Left, Right}
  wire [6:0] joy1_deco = {
    input_buttons_x, input_buttons_a, input_buttons_b,
    input_buttons_right, input_buttons_left, input_buttons_down, input_buttons_up
  };

  wire sdram_init;
  wire core_rst = rst48 | sdram_init | ~core_running | dwnld_busy;

  jtcninja_game_sdram u_game (
    .rst(core_rst), .clk(clk48), .rst24(rst24), .clk24(clk24),
    .rst96(rst96),  .clk96(clk96),
    .pxl2_cen(pxl2_cen), .pxl_cen(pxl_cen),
    .red(game_r), .green(game_g), .blue(game_b),
    .LHBL(LHBL), .LVBL(LVBL), .HS(HS), .VS(VS),
    .cab_1p({3'b111, ~input_buttons_start}),
    .coin({3'b111, ~input_buttons_select}),
    .joystick1(~joy1_deco), .joystick2(7'h7F), .joystick3(7'h7F), .joystick4(7'h7F),
    .dial_x(2'd0), .dial_y(2'd0),
    .joyana_l1(16'd0), .joyana_l2(16'd0), .joyana_l3(16'd0), .joyana_l4(16'd0),
    .joyana_r1(16'd0), .joyana_r2(16'd0), .joyana_r3(16'd0), .joyana_r4(16'd0),
    .snd_en(6'h3F), .snd_vol(8'hFF),
    .status(status_reg), .dipsw(dipsw_reg),
    .dip_pause(1'b1), .dip_test(1'b1), .service(1'b1), .tilt(1'b1),
    .dip_flip(), .dip_fxlevel(2'b11),
    .st_addr(8'd0), .st_dout(), .gfx_en(4'hF), .debug_bus(8'd0), .debug_view(),
    .ioctl_addr(ioctl_addr_r), .ioctl_dout(ioctl_dout_r),
    .ioctl_wr(ioctl_wr_r), .ioctl_rom(ioctl_rom_r), .ioctl_ram(1'b0), .ioctl_cart(1'b0),
    .dwnld_busy(dwnld_busy), .data_read(sdram_rdata),
    .ba0_addr(ba0_addr), .ba1_addr(ba1_addr), .ba2_addr(ba2_addr), .ba3_addr(ba3_addr),
    .ba_rd(ba_rd), .ba_wr(ba_wr), .ba_dst(ba_dst), .ba_dok(ba_dok), .ba_rdy(ba_rdy), .ba_ack(ba_ack),
    .ba0_din(ba0_din), .ba1_din(ba1_din), .ba2_din(ba2_din), .ba3_din(ba3_din),
    .ba0_dsn(ba0_dsn), .ba1_dsn(ba1_dsn), .ba2_dsn(ba2_dsn), .ba3_dsn(ba3_dsn),
    .prog_data(prog_data), .prog_rdy(prog_rdy), .prog_ack(prog_ack), .prog_dst(prog_dst), .prog_dok(prog_dok),
    .prog_ba(prog_ba), .prog_we(prog_we), .prog_rd(prog_rd), .prog_mask(prog_mask), .prog_addr(prog_addr),
    .snd(game_snd), .snd_vu(), .snd_peak(), .sample()
  );

  assign audio_left  = game_snd;
  assign audio_right = game_snd;

  wire sdram_cs_n;
  reg [11:0] rfsh_cnt = 12'd0;
  always @(posedge clk48) begin
    if (rst48) rfsh_cnt <= 12'd0;
    else if (rfsh_cnt == 12'd2999) rfsh_cnt <= 12'd0;
    else rfsh_cnt <= rfsh_cnt + 12'd1;
  end
  wire rfsh_sig = core_rst ? (rfsh_cnt == 12'd0) : ~LHBL;

  jtframe_sdram64 #(.AW(22), .HF(0), .MISTER(0)) u_sdram (
    .rst(rst48), .clk(clk48), .init(sdram_init),
    .ba0_addr(ba0_addr), .ba1_addr(ba1_addr), .ba2_addr(ba2_addr), .ba3_addr(ba3_addr),
    .rd(ba_rd), .wr(ba_wr),
    .ba0_din(ba0_din), .ba0_dsn(ba0_dsn),
    .ba1_din(ba1_din), .ba1_dsn(ba1_dsn),
    .ba2_din(ba2_din), .ba2_dsn(ba2_dsn),
    .ba3_din(ba3_din), .ba3_dsn(ba3_dsn),
    .rdy(ba_rdy), .ack(ba_ack), .dok(ba_dok), .dst(ba_dst),
    .prog_en(dwnld_busy), .prog_addr(prog_addr), .prog_rd(prog_rd), .prog_wr(prog_we),
    .prog_din(prog_data), .prog_dsn(prog_mask), .prog_ba(prog_ba),
    .prog_dst(prog_dst), .prog_dok(prog_dok), .prog_rdy(prog_rdy), .prog_ack(prog_ack),
    .rfsh(rfsh_sig), .dout(sdram_rdata),
    .sdram_dq(), .sdram_dq_in(sdram_dataIn), .sdram_dq_out(sdram_dataOut), .sdram_dq_oe(sdram_dataDir),
    .sdram_a(sdram_address), .sdram_dqml(sdram_dqm[0]), .sdram_dqmh(sdram_dqm[1]),
    .sdram_nwe(sdram_we), .sdram_ncas(sdram_cas), .sdram_nras(sdram_ras),
    .sdram_ncs(sdram_cs_n), .sdram_ba(sdram_bank), .sdram_cke(sdram_cke[0])
  );

  assign sdram_cke[1] = sdram_cke[0];
  assign sdram_cs     = {1'b1, sdram_cs_n};

  // 视频输出 + CRT 扫描线 (user_reg_0[9:8]: 0=Off, 1=25%, 2=50%, 3=75%)
  reg [8:0] x_cnt = 9'd0;
  reg [8:0] y_cnt = 9'd0;
  reg lhbl_d = 1'b0, lvbl_d = 1'b0;
  always @(posedge clk48) begin
    if (pxl_cen) begin
      lhbl_d <= LHBL;
      lvbl_d <= LVBL;
      if (LVBL && !lvbl_d) y_cnt <= 9'd0;
      else if (!LHBL && lhbl_d && LVBL) y_cnt <= y_cnt + 9'd1;
      if (LHBL && !lhbl_d) x_cnt <= 9'd0;
      else if (LHBL) x_cnt <= x_cnt + 9'd1;
    end
  end

  wire [1:0] scanline_mode = user_reg_0[9:8];
  wire scan_odd = y_cnt[0];
  wire [4:0] r5 = game_r[7:3];
  wire [4:0] g5 = game_g[7:3];
  wire [4:0] b5 = game_b[7:3];

  function automatic [4:0] apply_scan(input [4:0] c, input [1:0] mode, input odd);
    if (!odd || mode == 2'd0)      apply_scan = c;
    else if (mode == 2'd1)         apply_scan = c - (c >> 2); // 25%
    else if (mode == 2'd2)         apply_scan = c >> 1;       // 50%
    else                           apply_scan = c >> 2;       // 75%
  endfunction

  assign video_data_r     = apply_scan(r5, scanline_mode, scan_odd);
  assign video_data_g     = apply_scan(g5, scanline_mode, scan_odd);
  assign video_data_b     = apply_scan(b5, scanline_mode, scan_odd);
  assign video_dataEnable = pxl_cen && LHBL && LVBL;
  assign video_vblank     = ~LVBL;
  assign video_hblank     = ~LHBL;

endmodule
