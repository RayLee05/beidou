# Tighten standard-cell lib pin limits in memory (from yj/post); I/O libs unchanged.
set post_core_libpins [get_lib_pins tcbn28hpcplusbwp40p140*/*/*]
set post_trans_changed 0
set post_cap_changed 0
foreach_in_collection pin $post_core_libpins {
    set transition [get_attribute -quiet $pin max_transition]
    if {[string is double -strict $transition] && ($transition > 0.500 || $transition <= 0)} {
        set_max_transition 0.500 $pin
        incr post_trans_changed
    }
    set capacitance [get_attribute -quiet $pin max_capacitance]
    if {[string is double -strict $capacitance] && ($capacitance > 0.200 || $capacitance <= 0)} {
        set_max_capacitance 0.200 $pin
        incr post_cap_changed
    }
}
puts "CORE_DRC_LIMITS libpins=[sizeof_collection $post_core_libpins] trans_fix=$post_trans_changed cap_fix=$post_cap_changed"