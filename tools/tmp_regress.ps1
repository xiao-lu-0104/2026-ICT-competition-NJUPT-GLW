#tmp: regression after (a) FIR cascade 8->4  (b) dma6 loop-back arithmetic split
#usage: pwsh -NoProfile -File tools/tmp_regress.ps1   (from E:\ICT)
$ErrorActionPreference = 'Continue'
$glbl = 'D:\Xilinx\Vivado\2022.2\data\verilog\src\glbl.v'
$fir  = @('src/fir/filt_fir.v','src/fir/filt_fir_fixed_core.v','src/fir/filt_fir_fixed_core_dual.v',
          'src/fir/filt_fir_fixed_core_quad.v',
          'src/fir/fir_dsp.v','src/fir/fixed_round_shift_saturate.v','src/fir/signed_saturate_resize.v')
$soccommon = @('src/axi/axi_crossbar.v','src/axi/axi_sram_ctrl.v','src/axi/fir_wrap.v','src/axi/dma6.v')

function Run-TB {
  param([string]$tb, [string]$snap, [string[]]$srcs)
  Write-Host "=== $tb ==="
  $log = "reg_$tb.log"
  & xvlog @srcs $glbl *> $log
  & xelab $tb glbl -L unisims_ver -timescale 1ns/1ps -s $snap *>> $log
  & xsim $snap -runall *>> $log
  Write-Host ("  exit=" + $LASTEXITCODE)
  Select-String -Path $log -Pattern 'PASS|FAIL|MISMATCH|Error:|ERROR' | Select-Object -Last 8 | ForEach-Object { "  " + $_.Line }
}

Run-TB 'tb_fir_vec'      'vec'      ($fir + 'src/sim/tb_fir_vec.v')
Run-TB 'tb_fir_vec_cps1' 'veccps1'  ($fir + 'src/sim/tb_fir_vec_cps1.v')
Run-TB 'tb_fir_pack'     'pack'     ($fir + 'src/axi/fir_wrap.v' + 'src/sim/tb_fir_pack.v')
Run-TB 'tb_fir_cont'     'cont'     ($fir + 'src/axi/fir_wrap.v' + 'src/sim/tb_fir_cont.v')
Run-TB 'tb_fir'          'fir'      ($fir + 'src/sim/tb_fir.v')
Run-TB 'tb_fir_wrap'     'wrap'     ($fir + 'src/axi/fir_wrap.v' + 'src/sim/tb_fir_wrap.v')
Run-TB 'tb_dma'          'dma'      (@('src/axi/dma6.v','src/sim/model/axi_ram.v') + 'src/sim/tb_dma.v')
Run-TB 'tb_perf'         'perf'     ($soccommon + $fir + 'src/sim/tb_perf.v')
Run-TB 'tb_soc_top'      'soc'      (@('src/soc/soc_top.v','src/soc/m0_wrap.v','src/axi/ahb2axi.v','src/axi/axi2apb.v','src/uart/uart.v',
                                       'src/m0-Kernel/cortexm0ds_logic.v','src/m0-Kernel/CORTEXM0INTEGRATION.v') + $soccommon + $fir + 'src/sim/tb_soc_top.v')
Run-TB 'tb_fir_quad'     'quad'     ($fir + @('src/fir/float_to_fixed_pipeline.v','src/fir/fixed_to_float_pipeline.v',
                                       'src/fir/filt_fir_fixed_core_quad.v','src/fir/filt_fir_fixed_core_dual.v','src/fir/filt_fir.v',
                                       'src/sim/tb_fir_quad.v'))
Run-TB 'tb_quad_mini'    'qmini'    (@('src/fir/filt_fir_fixed_core_quad.v','src/fir/fir_dsp.v',
                                       'src/fir/fixed_round_shift_saturate.v','src/fir/signed_saturate_resize.v',
                                       'src/sim/tb_quad_mini.v'))
Run-TB 'tb_fir_wrap_quad' 'qfwrap'  ($fir + 'src/axi/fir_wrap.v' + 'src/sim/tb_fir_wrap_quad.v')

Write-Host "=== tb_fir_quad (continuous feed) ==="
& xsim quad -runall -testplusarg cont *> reg_tb_fir_quad_cont.log
Select-String -Path reg_tb_fir_quad_cont.log -Pattern 'PASS|FAIL|MISMATCH' | Select-Object -Last 8 | ForEach-Object { "  " + $_.Line }
Write-Host "ALL DONE"
