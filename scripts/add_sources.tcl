# Run from Vivado Tcl Console after opening the project.
add_files [glob ./rtl/iterative/*.v]
add_files [glob ./rtl/pipelined/*.v]
add_files [glob ./rtl/top/*.v]
add_files -fileset sim_1 [glob ./sim/*.v]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
