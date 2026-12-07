# ==============================================================================
# EE2003 Group S2.G12 - Week 10 Basys3 On-Board Live Demo Project
# Tested target: Vivado 2015.3 (works with 2015.1+).
#
# Usage (Vivado Tcl Console):
#   cd "C:/Users/<you>/Downloads/Digital design project"
#   source scripts/create_demo_project.tcl
# Then click: Generate Bitstream -> Open Hardware Manager -> Auto Connect
# -> Program Device.
# ==============================================================================

set proj_name "gas_demo"
set part      "xc7a35tcpg236-1"
set root      [file normalize [file join [file dirname [info script]] ..]]
set proj_dir  [file join $root vivado_demo]

catch {close_project}
create_project $proj_name $proj_dir -part $part -force
set_property target_language    VHDL      [current_project]
set_property simulator_language VHDL      [current_project]
set_property default_lib        xil_defaultlib [current_project]

set rtl_files [list \
    [file join $root rtl pkg gas_detector_pkg.vhd] \
    [file join $root rtl primitives sync_2ff.vhd] \
    [file join $root rtl primitives debouncer.vhd] \
    [file join $root rtl primitives toggle_ff.vhd] \
    [file join $root rtl primitives mute_ff.vhd] \
    [file join $root rtl primitives tick_counter.vhd] \
    [file join $root rtl primitives timebase_gen.vhd] \
    [file join $root rtl primitives warmup_counter.vhd] \
    [file join $root rtl primitives g10_history_reg.vhd] \
    [file join $root rtl core gas_main_fsm.vhd] \
    [file join $root rtl core countdown_fsm.vhd] \
    [file join $root rtl demo basys3_board_demo.vhd] \
]
add_files -norecurse -fileset sources_1 $rtl_files
set_property top basys3_board_demo [get_filesets sources_1]

add_files -norecurse -fileset constrs_1 [list [file join $root constraints basys3_board_demo.xdc]]

update_compile_order -fileset sources_1

puts "=================================================================="
puts " Basys3 Demo Project created: $proj_dir/$proj_name.xpr"
puts " Next step: Click 'Generate Bitstream', then connect Basys3 via"
puts " USB -> Open Hardware Manager -> Auto Connect -> Program Device."
puts "=================================================================="
