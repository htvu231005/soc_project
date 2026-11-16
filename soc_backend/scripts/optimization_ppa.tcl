read_db /home/s23521798/soc_project/soc_backend/outputs/checkpoints/soc_top_100mhz_1794625401_88361/pre_syn.db
set_db syn_generic_effort medium 
set_db syn_map_effort medium 
set_db syn_opt_effort medium
 
set_db dp_analytical_opt extreme 
set_db dp_area_mode false
set_db dp_sharing advanced

syn_generic 
syn_map
syn_opt
