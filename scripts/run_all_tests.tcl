# ==============================================================================
# EE2003 Group S2.G12 - run every Week 10 testbench one after another.
# Run AFTER create_project.tcl, with the project open:
#   source scripts/run_all_tests.tcl
# Each testbench prints "ALL TESTS PASSED" or "FAIL: ..." in the Tcl console.
# ==============================================================================

set tbs {tb_input_ffs tb_counters tb_sensor_path tb_gas_main_fsm}

foreach tb $tbs {
    puts "\n================ $tb ================"
    set_property top $tb [get_filesets sim_1]
    update_compile_order -fileset sim_1
    launch_simulation -simset sim_1 -mode behavioral
    run all
    close_sim -force
}
puts "\nDone. Search the log above for 'FAIL' or 'ALL TESTS PASSED'."
