# ==============================================================================
# EE2003 Group S2.G12 - Gas Leak Detector
# create_project.tcl - rebuilds the Vivado project from the sources in git.
# Tested target: Vivado 2015.3 (works with 2015.1+).
#
# Usage (Vivado Tcl Console):
#   cd "C:/Users/<you>/Downloads/Digital design project"
#   source scripts/create_project.tcl
# or from a terminal:
#   vivado -mode batch -source scripts/create_project.tcl
# ==============================================================================

set proj_name "gas_detector"
set part      "xc7a35tcpg236-1"
set root      [file normalize [file join [file dirname [info script]] ..]]
set proj_dir  [file join $root vivado]

catch {close_project}
create_project $proj_name $proj_dir -part $part -force
set_property target_language    VHDL      [current_project]
set_property simulator_language VHDL      [current_project]
set_property default_lib        xil_defaultlib [current_project]

# ---- Design sources (package first) -----------------------------------------
set rtl_files [list \
    [file join $root rtl pkg gas_detector_pkg.vhd] \
]
foreach dir {primitives core peripherals} {
    foreach f [lsort [glob -nocomplain [file join $root rtl $dir *.vhd]]] {
        lappend rtl_files $f
    }
}
lappend rtl_files [file join $root rtl gas_detector_top.vhd]
add_files -norecurse -fileset sources_1 $rtl_files
set_property top gas_detector_top [get_filesets sources_1]

# ---- Constraints -------------------------------------------------------------
add_files -norecurse -fileset constrs_1 [list [file join $root constraints basys3_gas_detector.xdc]]

# ---- Simulation sources ------------------------------------------------------
set tb_files [lsort [glob -nocomplain [file join $root tb *.vhd]]]
add_files -norecurse -fileset sim_1 $tb_files
set_property top tb_gas_main_fsm [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]
# unit testbenches stop their own clock (< 100 us); tb_gas_detector_top needs 'run all'
set_property -name {xsim.simulate.runtime} -value {1ms} -objects [get_filesets sim_1]
# Fix Vivado 2015.3 xelab multi-thread teardown hang on Windows 10/11
set_property -name {xsim.elaborate.mt_level} -value {off} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "=================================================================="
puts " Project created: $proj_dir/$proj_name.xpr"
puts " Simulation top : tb_gas_main_fsm  (change in Simulation Settings)"
puts " All tests      : source scripts/run_all_tests.tcl"
puts " Full system    : tb_gas_detector_top (use 'run all', about 30 ms)"
puts "=================================================================="
