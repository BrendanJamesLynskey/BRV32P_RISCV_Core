## The rings are combinational loops by design; zkr_ro_source.v allows them with an attribute. Treat the sampler's first
## flip-flop as asynchronous to them (its input has no clock relation, which is the point).
set_false_path -to [get_pins -hier -filter {NAME =~ *u_src/s1_reg/D}]
