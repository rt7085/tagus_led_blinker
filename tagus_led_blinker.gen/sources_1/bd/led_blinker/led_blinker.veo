// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
// -------------------------------------------------------------------------------
// This file contains confidential and proprietary information
// of AMD and is protected under U.S. and international copyright
// and other intellectual property laws.
//
// DISCLAIMER
// This disclaimer is not a license and does not grant any
// rights to the materials distributed herewith. Except as
// otherwise provided in a valid license issued to you by
// AMD, and to the maximum extent permitted by applicable
// law: (1) THESE MATERIALS ARE MADE AVAILABLE "AS IS" AND
// WITH ALL FAULTS, AND AMD HEREBY DISCLAIMS ALL WARRANTIES
// AND CONDITIONS, EXPRESS, IMPLIED, OR STATUTORY, INCLUDING
// BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY, NON-
// INFRINGEMENT, OR FITNESS FOR ANY PARTICULAR PURPOSE; and
// (2) AMD shall not be liable (whether in contract or tort,
// including negligence, or under any other theory of
// liability) for any loss or damage of any kind or nature
// related to, arising under or in connection with these
// materials, including for any direct, or any indirect,
// special, incidental, or consequential loss or damage
// (including loss of data, profits, goodwill, or any type of
// loss or damage suffered as a result of any action brought
// by a third party) even if such damage or loss was
// reasonably foreseeable or AMD had been advised of the
// possibility of the same.
//
// CRITICAL APPLICATIONS
// AMD products are not designed or intended to be fail-
// safe, or for use in any application requiring fail-safe
// performance, such as life-support or safety devices or
// systems, Class III medical devices, nuclear facilities,
// applications related to the deployment of airbags, or any
// other applications that could lead to death, personal
// injury, or severe property or environmental damage
// (individually and collectively, "Critical
// Applications"). Customer assumes the sole risk and
// liability of any use of AMD products in Critical
// Applications, subject only to applicable laws and
// regulations governing limitations on product liability.
//
// THIS COPYRIGHT NOTICE AND DISCLAIMER MUST BE RETAINED AS
// PART OF THIS FILE AT ALL TIMES.
//
// DO NOT MODIFY THIS FILE.

// MODULE VLNV: amd.com:blockdesign:led_blinker:1.0

// The following must be inserted into your Verilog file for this
// module to be instantiated. Change the instance name and port connections
// (in parentheses) to your own signal names.

// INST_TAG     ------ Begin cut for INSTANTIATION Template ------
led_blinker your_instance_name (
  .usb_uart_rxd(usb_uart_rxd), // input wire usb_uart_rxd
  .usb_uart_txd(usb_uart_txd), // output wire usb_uart_txd
  .rgb_led_tri_o(rgb_led_tri_o), // output wire [2:0] rgb_led_tri_o
  .ddr3_sdram_dq(ddr3_sdram_dq), // inout wire [15:0] ddr3_sdram_dq
  .ddr3_sdram_dqs_p(ddr3_sdram_dqs_p), // inout wire [1:0] ddr3_sdram_dqs_p
  .ddr3_sdram_dqs_n(ddr3_sdram_dqs_n), // inout wire [1:0] ddr3_sdram_dqs_n
  .ddr3_sdram_addr(ddr3_sdram_addr), // output wire [13:0] ddr3_sdram_addr
  .ddr3_sdram_ba(ddr3_sdram_ba), // output wire [2:0] ddr3_sdram_ba
  .ddr3_sdram_ras_n(ddr3_sdram_ras_n), // output wire ddr3_sdram_ras_n
  .ddr3_sdram_cas_n(ddr3_sdram_cas_n), // output wire ddr3_sdram_cas_n
  .ddr3_sdram_we_n(ddr3_sdram_we_n), // output wire ddr3_sdram_we_n
  .ddr3_sdram_reset_n(ddr3_sdram_reset_n), // output wire ddr3_sdram_reset_n
  .ddr3_sdram_ck_p(ddr3_sdram_ck_p), // output wire [0:0] ddr3_sdram_ck_p
  .ddr3_sdram_ck_n(ddr3_sdram_ck_n), // output wire [0:0] ddr3_sdram_ck_n
  .ddr3_sdram_cke(ddr3_sdram_cke), // output wire [0:0] ddr3_sdram_cke
  .ddr3_sdram_cs_n(ddr3_sdram_cs_n), // output wire [0:0] ddr3_sdram_cs_n
  .ddr3_sdram_dm(ddr3_sdram_dm), // output wire [1:0] ddr3_sdram_dm
  .ddr3_sdram_odt(ddr3_sdram_odt), // output wire [0:0] ddr3_sdram_odt
  .pcie_rxn(pcie_rxn), // input wire pcie_rxn
  .pcie_rxp(pcie_rxp), // input wire pcie_rxp
  .pcie_txn(pcie_txn), // output wire pcie_txn
  .pcie_txp(pcie_txp), // output wire pcie_txp
  .pcie_refclk_clk_n(pcie_refclk_clk_n), // input wire pcie_refclk_clk_n
  .pcie_refclk_clk_p(pcie_refclk_clk_p), // input wire pcie_refclk_clk_p
  .EEPROM_IIC_0_scl_i(EEPROM_IIC_0_scl_i), // input wire EEPROM_IIC_0_scl_i
  .EEPROM_IIC_0_scl_o(EEPROM_IIC_0_scl_o), // output wire EEPROM_IIC_0_scl_o
  .EEPROM_IIC_0_scl_t(EEPROM_IIC_0_scl_t), // output wire EEPROM_IIC_0_scl_t
  .EEPROM_IIC_0_sda_i(EEPROM_IIC_0_sda_i), // input wire EEPROM_IIC_0_sda_i
  .EEPROM_IIC_0_sda_o(EEPROM_IIC_0_sda_o), // output wire EEPROM_IIC_0_sda_o
  .EEPROM_IIC_0_sda_t(EEPROM_IIC_0_sda_t), // output wire EEPROM_IIC_0_sda_t
  .SFP1_IIC_scl_i(SFP1_IIC_scl_i), // input wire SFP1_IIC_scl_i
  .SFP1_IIC_scl_o(SFP1_IIC_scl_o), // output wire SFP1_IIC_scl_o
  .SFP1_IIC_scl_t(SFP1_IIC_scl_t), // output wire SFP1_IIC_scl_t
  .SFP1_IIC_sda_i(SFP1_IIC_sda_i), // input wire SFP1_IIC_sda_i
  .SFP1_IIC_sda_o(SFP1_IIC_sda_o), // output wire SFP1_IIC_sda_o
  .SFP1_IIC_sda_t(SFP1_IIC_sda_t), // output wire SFP1_IIC_sda_t
  .SFP2_IIC_scl_i(SFP2_IIC_scl_i), // input wire SFP2_IIC_scl_i
  .SFP2_IIC_scl_o(SFP2_IIC_scl_o), // output wire SFP2_IIC_scl_o
  .SFP2_IIC_scl_t(SFP2_IIC_scl_t), // output wire SFP2_IIC_scl_t
  .SFP2_IIC_sda_i(SFP2_IIC_sda_i), // input wire SFP2_IIC_sda_i
  .SFP2_IIC_sda_o(SFP2_IIC_sda_o), // output wire SFP2_IIC_sda_o
  .SFP2_IIC_sda_t(SFP2_IIC_sda_t), // output wire SFP2_IIC_sda_t
  .FMC_IIC_scl_i(FMC_IIC_scl_i), // input wire FMC_IIC_scl_i
  .FMC_IIC_scl_o(FMC_IIC_scl_o), // output wire FMC_IIC_scl_o
  .FMC_IIC_scl_t(FMC_IIC_scl_t), // output wire FMC_IIC_scl_t
  .FMC_IIC_sda_i(FMC_IIC_sda_i), // input wire FMC_IIC_sda_i
  .FMC_IIC_sda_o(FMC_IIC_sda_o), // output wire FMC_IIC_sda_o
  .FMC_IIC_sda_t(FMC_IIC_sda_t), // output wire FMC_IIC_sda_t
  .clk(clk), // input wire clk
  .reset(reset), // input wire reset
  .pcie_perstn(pcie_perstn), // input wire pcie_perstn
  .SFP1_TX_DSBL(SFP1_TX_DSBL), // output wire [0:0] SFP1_TX_DSBL
  .SFP1_RX_LOS(SFP1_RX_LOS), // input wire [0:0] SFP1_RX_LOS
  .SFP1_TX_FLT(SFP1_TX_FLT), // input wire [0:0] SFP1_TX_FLT
  .SFP1_MOD_ABS(SFP1_MOD_ABS), // input wire [0:0] SFP1_MOD_ABS
  .SFP2_TX_DSBL(SFP2_TX_DSBL), // output wire [0:0] SFP2_TX_DSBL
  .SFP2_TX_FLT(SFP2_TX_FLT), // input wire [0:0] SFP2_TX_FLT
  .SFP2_RX_LOS(SFP2_RX_LOS), // input wire [0:0] SFP2_RX_LOS
  .SFP2_MOD_ABS(SFP2_MOD_ABS), // input wire [0:0] SFP2_MOD_ABS
  .CS2000_LOCK(CS2000_LOCK), // input wire [0:0] CS2000_LOCK
  .bclk_0(bclk_0), // input wire bclk_0
  .fsync_0(fsync_0), // input wire fsync_0
  .sdata_in_0(sdata_in_0) // input wire [0:0] sdata_in_0
);
// INST_TAG_END ------  End cut for INSTANTIATION Template  ------

// You must compile the wrapper file led_blinker.v when simulating
// the module, led_blinker. When compiling the wrapper file, be sure to
// reference the Verilog simulation library.
