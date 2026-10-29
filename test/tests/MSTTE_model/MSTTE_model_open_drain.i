# MSTTE FLiNaK loop: pump coastdown and gravity drain (two-branch model).
#
# The loop starts at steady state with heated outer walls on legs 1-5 and the
# pump running. The pump trips at pump_off_time (natural circulation). At
# heater_off_time the heaters switch off and the drain valve opens; the salt
# drains by gravity and argon cover gas replaces it.
#
# Hydraulics
#   Valve closed: closed loop, m1 = m2, m3 = 0.
#   Valve open: the loop is cut at the top (z_top) into two branches that share
#   only the junction gauge pressure Pj (relative to the cover gas):
#     branch A = legs 1-5,    flow m1 (+ = junction -> top, m1 < 0 while draining)
#     branch B = legs 8, 7, 6, flow m2 (+ = top -> junction)
#     drain flow m3 = m2 - m1; Pj follows from the drain-line loss law (drain_law).
#   Salt inventory of each branch is s = salt volume / flow_area [m], measured
#   along the branch from the drain port. Leg fill fractions
#   phi_i = clip((s - slo_i)/L_i, 0, 1) blend FLiNaK -> argon in fp1..fp8.
#   Momentum kernels: v = m/(rho_ref A); reference_pressure_drop = P_out - P_in
#   along the flow.
#
# Requires an application build providing:
#   - ADIncompressibleMomentumSPScalarKernel and
#     ADCoupledPressureIncompressibleMomentumSPScalarKernel with a vector 'fp'
#     (one fluid-property object per leg);
#   - ADIncompressibleEnergySPScalarKernel and ADPipeInnerWallTemperatureScalarKernel
#     with heat_transfer_bulk_temperature (set to 'node' on all legs);
#   - BlendedFluidProperties.
# Requires the data file furnace_ambient.csv (leg-8 furnace ambient temperature).
#
# Legs (closed-loop flow order 1 -> 8; the drain port is between legs 8 and 1, z = 0):
#   1  up, 5 deg incline, contains the HIS   heated, then room ambient
#   2  vertical up                           heated, then room ambient
#   3  vertical up, test section             heated, then room ambient (test_HTC)
#   4  vertical up                           heated, then room ambient
#   5  up, 5 deg incline, to z_top           heated, then room ambient
#   6  vertical down                         room ambient
#   7  down, 5 deg incline                   room ambient
#   8  down to the drain port, pump          furnace ambient (furnace_ambient.csv)

# ---- geometry [m] ----
outer_diameter = 0.0381
wall_thickness = 0.00305
inner_diameter = '${fparse outer_diameter-2.0*wall_thickness}'
flow_area = '${fparse pi/4.0*inner_diameter^2}'
flow_perimeter = '${fparse pi*inner_diameter}'
wall_area_inner = '${fparse pi/4.0*((inner_diameter+wall_thickness)^2 - inner_diameter^2)}'
wall_area_outer = '${fparse pi/4.0*(outer_diameter^2 - (inner_diameter+wall_thickness)^2)}'
wall_mid_perimeter = '${fparse pi*(inner_diameter+wall_thickness)}'
wall_outer_perimeter = '${fparse pi*outer_diameter}'
length1 = ${fparse (2.54/100*(8.82+15.24))}
length2 = 0.427
length3 = 0.359
length4 = 0.103
length5 = 0.356
length6 = 0.797
length7 = 0.076
length8 = ${fparse 0.450+0.315+0.465+0.400}
height_change1 = ${fparse length1*sin(5/180*pi)}
height_change2 = ${length2}
height_change3 = ${length3}
height_change4 = ${length4}
height_change5 = ${fparse length5*sin(5/180*pi)}
height_change6 = -${length6}
height_change7 = ${fparse -length7*sin(5/180*pi)}
# Leg 8 closes the loop exactly (measured -0.1697 m). The 3.3e-5 m rounding error
# would otherwise leave a net loop head and, after the drain, a spurious argon flow.
height_change8 = ${fparse -(height_change1 + height_change2 + height_change3 + height_change4 + height_change5 + height_change6 + height_change7)}
# Elevations of the lower / upper end of each leg
zlo1 = 0.000
zhi1 = ${height_change1}
zlo2 = ${zhi1}
zhi2 = ${fparse zlo2+height_change2}
zlo3 = ${zhi2}
zhi3 = ${fparse zlo3+height_change3}
zlo4 = ${zhi3}
zhi4 = ${fparse zlo4+height_change4}
zlo5 = ${zhi4}
zhi5 = ${fparse zlo5+height_change5}
zhi6 = ${zhi5}
zlo6 = ${fparse zhi6+height_change6}
zhi7 = ${zlo6}
zlo7 = ${fparse zhi7+height_change7}
zlo8 = 0.000
zhi8 = ${zlo7}
z_top = ${zhi5} # highest point of the loop; cover gas enters here
# Axial wall-conduction spacing between neighbouring leg centres
harmonic_length12 = '${fparse length1/2 + length2/2}'
harmonic_length23 = '${fparse length2/2 + length3/2}'
harmonic_length34 = '${fparse length3/2 + length4/2}'
harmonic_length45 = '${fparse length4/2 + length5/2}'
harmonic_length56 = '${fparse length5/2 + length6/2}'
harmonic_length67 = '${fparse length6/2 + length7/2}'
# +2.0 m: extra conduction length for the insulation between leg 7 and the furnace (leg 8)
harmonic_length78 = '${fparse length7/2 + length8/2 + 2.0}'
# +2.0 m: extra conduction length for the insulation between leg 1 and the furnace (leg 8)
harmonic_length81 = '${fparse length8/2 + length1/2 + 2.0}'

# ---- hydraulics ----
roughness = 0.000015                               # [m]
plenum_pressure = ${fparse (1.0+14.7)*6894.8}      # [Pa] reference (cover-gas) pressure
steady_pump_gain = 153349.2                        # [Pa] pump pressure rise before the trip
HIS_loss = 1.0
forms_loss1 = ${fparse 1.25 + 1.25 + HIS_loss + 2.0} # two elbows + HIS + two ports
forms_loss2 = 1.25 # elbow
forms_loss3 = 0.0  # straight test section
forms_loss4 = 1.25 # elbow
forms_loss5 = 2.0  # two ports
forms_loss6 = 1.25 # elbow
forms_loss7 = 1.25 # elbow
forms_loss8 = 3.0  # two ~90 deg elbows + one ~45 deg elbow

# ---- thermal ----
steady_temperature = ${fparse 550.0+273.15}                # [K] initial salt/wall temperature; heated wall setpoint
rho_salt_ref = ${fparse 2729.0-0.73*(550.0+273.15)}       # [kg/m3] FLiNaK density at steady_temperature
room_temperature = 293.15 # [K] ambient for legs 1-7
ambient_HTC = 1.5         # [W/m2-K] outer wall to ambient
test_HTC = 6.0            # [W/m2-K] outer wall to ambient, test section (leg 3)

# ---- event schedule (override on the command line if needed) ----
pump_off_time = 7200.0               # [s] pump trips
heater_off_time = 13000.0            # [s] heaters on legs 1-5 switched off
valve_open_time = ${heater_off_time} # [s] drain valve opens
valve_ramp = 5.0                     # [s] valve opening ramp

# ---- drain line: Pj - P_drain = K/(2 rho A_d^2) * m3|m3| / valve_open^2 ----
drain_diameter = ${fparse inner_diameter}
drain_area = ${fparse pi/4.0*drain_diameter^2}
drain_K = 5.0     # [-] total loss: entrance + valve + fittings + f L/D + exit
K_back = 1.0e4    # [-] loss multiplier for backflow (m3 < 0): drain acts as a check valve
v_min = 1.0e-3    # [-] floor on valve opening in the loss law
m3_eps = 1.0e-6   # [kg/s] smoothing of m3|m3|

# ---- salt inventory: start of each leg along its branch, s measured from the drain port ----
slo1 = 0.0
slo2 = ${length1}
slo3 = ${fparse length1+length2}
slo4 = ${fparse length1+length2+length3}
slo5 = ${fparse length1+length2+length3+length4}
s_full_a = ${fparse length1+length2+length3+length4+length5}
slo8 = 0.0
slo7 = ${length8}
slo6 = ${fparse length8+length7}
s_full_b = ${fparse length8+length7+length6}

# ---- argon ----
# Temperature-independent argon density (ideal gas at T_argon_ref): argon buoyancy is
# neglected by design. With rho_Ar(T), ~1 Pa differences between the gas columns of the
# empty branches would drive large flows through their tiny inertance.
T_argon_ref = ${steady_temperature}
rho_argon_ref = ${fparse plenum_pressure/(208.13*T_argon_ref)}
g_kernel = 9.80665 # [m/s2] same as the momentum kernels' default g
# Drain exits at z = 0 into a gas space equalised with the cover gas, so the exit gauge
# pressure is the argon column z_top. This makes the empty loop an exact equilibrium.
P_drain = ${fparse rho_argon_ref*g_kernel*z_top}

# ---- outflow limiter: a branch cannot lose more salt than it holds ----
t_lim = 0.1     # [s] outflow limited to (salt held)/t_lim
tau_flux = 0.01 # [s] relaxation time of excess outflow

head_closed = ${fparse rho_salt_ref*g_kernel*z_top} # [Pa] value of Pj, dPB while the valve is closed

# ---- time stepping ----
# Controls run at TIMESTEP_BEGIN with t = end of the step being solved; event_tol makes
# the step ending exactly on an event use the pre-event configuration.
event_tol = 1e-6
# dt(t) = min(dt_max, dt_min + dt_slope * distance to the nearest event)
dt_min = 0.1
dt_max = 300.0
dt_slope = 0.2
dphi_max = 0.05       # [-] max change of any leg fill fraction per step during the drain
ds_overdrain = 1.0e-4 # [m] salt length allowed below the drain port in one step

[FluidProperties]
    [FLiNaK]
        type = FlinakFluidProperties
    []
    [Argon]
        type = TemperaturePressureFunctionFluidProperties
        k = Argon_k
        mu = Argon_mu
        rho = Argon_rho
        cp = Argon_cp
    []
    [fp1]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi1_pp
    []
    [fp2]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi2_pp
    []
    [fp3]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi3_pp
    []
    [fp4]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi4_pp
    []
    [fp5]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi5_pp
    []
    [fp6]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi6_pp
    []
    [fp7]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi7_pp
    []
    [fp8]
        type = BlendedFluidProperties
        fp_liquid = FLiNaK
        fp_gas = Argon
        liquid_fraction = phi8_pp
    []
[]

[SolidProperties]
    [SS316]
        type = ThermalSS316Properties
    []
[]

[Functions]
    [heaters_on_fn]
        type = ParsedFunction
        expression = 'if(t < t_off + tol, 1, 0)'
        symbol_names = 't_off tol'
        symbol_values = '${heater_off_time} ${event_tol}'
    []
    [valve_closed_fn]
        type = ParsedFunction
        expression = 'if(t < t_open + tol, 1, 0)'
        symbol_names = 't_open tol'
        symbol_values = '${valve_open_time} ${event_tol}'
    []
    [valve_open_fn]
        type = ParsedFunction
        expression = 'if(t < t_open + tol, 0, min(1, (t - t_open) / ramp))'
        symbol_names = 't_open tol ramp'
        symbol_values = '${valve_open_time} ${event_tol} ${valve_ramp}'
    []
    [gas_open_fn]
        type = ParsedFunction
        expression = 'if(t < t_open + tol, 0, 1)'
        symbol_names = 't_open tol'
        symbol_values = '${valve_open_time} ${event_tol}'
    []
    # Pump kernels exist only in the closed-loop regime; each is toggled by one control.
    [pump_on_closed_fn]
        type = ParsedFunction
        expression = 'if(t < t_pump + tol, 1, 0) * if(t < t_open + tol, 1, 0)'
        symbol_names = 't_pump t_open tol'
        symbol_values = '${pump_off_time} ${valve_open_time} ${event_tol}'
    []
    [pump_off_closed_fn]
        type = ParsedFunction
        expression = 'if(t < t_pump + tol, 0, 1) * if(t < t_open + tol, 1, 0)'
        symbol_names = 't_pump t_open tol'
        symbol_values = '${pump_off_time} ${valve_open_time} ${event_tol}'
    []
    [dt_fn]
        type = ParsedFunction
        expression = 'min(dtmax, dtmin + slope * min(abs(t), min(abs(t - t_pump), abs(t - t_heat))))'
        symbol_names = 't_pump t_heat dtmin dtmax slope'
        symbol_values = '${pump_off_time} ${heater_off_time} ${dt_min} ${dt_max} ${dt_slope}'
    []
    # Argon property functions: x = temperature [K], y = pressure [Pa]; R = 208.13 J/kg-K.
    # p is clamped against wild trial values.
    [Argon_rho]
        type = ParsedFunction
        expression = 'max(y, 1.0e3) / (208.13 * T_ref)'
        symbol_names = 'T_ref'
        symbol_values = '${T_argon_ref}'
    []
    [Argon_cp]
        type = ParsedFunction
        expression = '520.3' # 5/2 R
    []
    [Argon_mu]
        type = ParsedFunction
        # Sutherland: mu0 = 2.125e-5 Pa-s at 273.15 K, S = 144 K
        expression = '2.125e-5 * (max(x, 250.0) / 273.15)^1.5 * (273.15 + 144.0) / (max(x, 250.0) + 144.0)'
    []
    [Argon_k]
        type = ParsedFunction
        # k = (15/4) R mu
        expression = '780.5 * 2.125e-5 * (max(x, 250.0) / 273.15)^1.5 * (273.15 + 144.0) / (max(x, 250.0) + 144.0)'
    []
    [leg8_ambientT]
        type = PiecewiseLinear
        data_file = 'furnace_ambient.csv'
        format = columns
    []
[]

[Controls]
    [heaters_switch]
        type = ConditionalFunctionEnableControl
        conditional_function = heaters_on_fn
        enable_objects = 'ScalarKernels::heatedouterwalltemp1 ScalarKernels::heatedouterwalltemp2
                          ScalarKernels::heatedouterwalltemp3 ScalarKernels::heatedouterwalltemp4
                          ScalarKernels::heatedouterwalltemp5'
        disable_objects = 'ScalarKernels::unheatedouterwalltemp1 ScalarKernels::outerwalltemp1_dt
                           ScalarKernels::unheatedouterwalltemp2 ScalarKernels::outerwalltemp2_dt
                           ScalarKernels::unheatedouterwalltemp3 ScalarKernels::outerwalltemp3_dt
                           ScalarKernels::unheatedouterwalltemp4 ScalarKernels::outerwalltemp4_dt
                           ScalarKernels::unheatedouterwalltemp5 ScalarKernels::outerwalltemp5_dt'
        reverse_on_false = true
        execute_on = 'INITIAL TIMESTEP_BEGIN'
    []
    [pump_on_switch]
        type = ConditionalFunctionEnableControl
        conditional_function = pump_on_closed_fn
        enable_objects = 'ScalarKernels::CA_leg_pump_on'
        reverse_on_false = true
        execute_on = 'INITIAL TIMESTEP_BEGIN'
    []
    [pump_off_switch]
        type = ConditionalFunctionEnableControl
        conditional_function = pump_off_closed_fn
        enable_objects = 'ScalarKernels::CA_leg_pump_off'
        reverse_on_false = true
        execute_on = 'INITIAL TIMESTEP_BEGIN'
    []
    # Closed loop -> two branches at valve_open_time
    [valve_switch]
        type = ConditionalFunctionEnableControl
        conditional_function = valve_closed_fn
        enable_objects = 'ScalarKernels::CA_leg_dt
                          ScalarKernels::junction_valve_closed ScalarKernels::drain_valve_closed
                          ScalarKernels::Pj_closed ScalarKernels::dPB_closed
                          ScalarKernels::salt_a_closed ScalarKernels::salt_b_closed'
        disable_objects = 'ScalarKernels::branchB_mom ScalarKernels::m2_dt
                           ScalarKernels::branchA_empty ScalarKernels::branchB_empty
                           ScalarKernels::junction_drain ScalarKernels::drain_law
                           ScalarKernels::dPc_drained ScalarKernels::dPB_drained
                           ScalarKernels::salt_a_open ScalarKernels::salt_a_dt
                           ScalarKernels::salt_b_open ScalarKernels::salt_b_dt'
        reverse_on_false = true
        execute_on = 'INITIAL TIMESTEP_BEGIN'
    []
[]

[Mesh]
    type = GeneratedMesh
    dim = 1
    xmin = 0
    xmax = 1
    nx = 1
[]

[Variables]
    [m1]
        family = SCALAR
        initial_condition = 0.1
    []
    [m2]
        family = SCALAR
        initial_condition = 0.1
    []
    [m3]
        family = SCALAR
        initial_condition = 0.0
    []
    [dPc]
        family = SCALAR
        initial_condition = 0.0
    []
    [s_a]
        family = SCALAR
        initial_condition = ${s_full_a}
    []
    [s_b]
        family = SCALAR
        initial_condition = ${s_full_b}
    []
    [dPB]
        family = SCALAR
        initial_condition = ${head_closed}
    []
    [Pj]
        family = SCALAR
        initial_condition = ${head_closed}
    []
    [T1]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi1]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two1]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [T2]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi2]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two2]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [T3]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi3]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two3]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [T4]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi4]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two4]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [T5]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi5]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two5]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [T6]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi6]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two6]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [T7]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi7]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two7]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [T8]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Twi8]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Two8]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
[]

[ScalarKernels]
    # ---------------- momentum: legs 1-5 (closed loop and branch A) ----------------
    [branchA_mom]
        type = ADIncompressibleMomentumSPScalarKernel
        variable = 'm1'
        reference_pressure_drop = 'dPc'
        temperatures = 'T1 T2 T3 T4 T5'
        fp = 'fp1 fp2 fp3 fp4 fp5'
        reference_fp = FLiNaK
        reference_pressure = ${plenum_pressure}
        areas = '${flow_area} ${flow_area} ${flow_area} ${flow_area} ${flow_area}'
        perimeters = '${flow_perimeter} ${flow_perimeter} ${flow_perimeter} ${flow_perimeter} ${flow_perimeter}'
        lengths = '${length1} ${length2} ${length3} ${length4} ${length5}'
        height_changes = '${height_change1} ${height_change2} ${height_change3} ${height_change4} ${height_change5}'
        forms_losses = '${forms_loss1} ${forms_loss2} ${forms_loss3} ${forms_loss4} ${forms_loss5}'
        pump_pressures = '0 0 0 0 0'
        roughnesses = '${roughness} ${roughness} ${roughness} ${roughness} ${roughness}'
    []
    [branchA_mom_dt]
        type = ADScalarTimeDerivative
        variable = 'm1'
    []

    # ---------------- closed-loop regime (valve closed) ----------------
    # Legs 6-8 momentum solved for dPc; m2 = m1, m3 = 0; Pj, dPB and inventories pinned.
    [CA_leg_pump_on]
        type = ADCoupledPressureIncompressibleMomentumSPScalarKernel
        variable = 'dPc'
        coupled_mass_flow_rate = 'm2'
        temperatures = 'T6 T7 T8'
        fp = 'fp6 fp7 fp8'
        reference_fp = FLiNaK
        reference_pressure = ${plenum_pressure}
        areas = '${flow_area} ${flow_area} ${flow_area}'
        perimeters = '${flow_perimeter} ${flow_perimeter} ${flow_perimeter}'
        lengths = '${length6} ${length7} ${length8}'
        height_changes = '${height_change6} ${height_change7} ${height_change8}'
        forms_losses = '${forms_loss6} ${forms_loss7} ${forms_loss8}'
        pump_pressures = '0 0 ${steady_pump_gain}'
        roughnesses = '${roughness} ${roughness} ${roughness}'
    []
    [CA_leg_pump_off]
        type = ADCoupledPressureIncompressibleMomentumSPScalarKernel
        enable = false
        variable = 'dPc'
        coupled_mass_flow_rate = 'm2'
        temperatures = 'T6 T7 T8'
        fp = 'fp6 fp7 fp8'
        reference_fp = FLiNaK
        reference_pressure = ${plenum_pressure}
        areas = '${flow_area} ${flow_area} ${flow_area}'
        perimeters = '${flow_perimeter} ${flow_perimeter} ${flow_perimeter}'
        lengths = '${length6} ${length7} ${length8}'
        height_changes = '${height_change6} ${height_change7} ${height_change8}'
        forms_losses = '${forms_loss6} ${forms_loss7} ${forms_loss8}'
        pump_pressures = '0 0 0'
        roughnesses = '${roughness} ${roughness} ${roughness}'
    []
    [CA_leg_dt]
        type = CoupledODETimeDerivative
        v = 'm2'
        variable = 'dPc'
    []
    [junction_valve_closed]
        type = ParsedODEKernel
        expression = 'm1 - m2'
        variable = m2
        coupled_variables = m1
    []
    [drain_valve_closed]
        type = ParsedODEKernel
        expression = 'm3'
        variable = m3
    []
    [Pj_closed]
        type = ParsedODEKernel
        variable = Pj
        expression = 'Pj - ${head_closed}'
    []
    [dPB_closed]
        type = ParsedODEKernel
        variable = dPB
        expression = 'dPB - ${head_closed}'
    []
    [salt_a_closed]
        type = ParsedODEKernel
        variable = s_a
        expression = 's_a - ${s_full_a}'
    []
    [salt_b_closed]
        type = ParsedODEKernel
        variable = s_b
        expression = 's_b - ${s_full_b}'
    []

    # ---------------- two-branch regime (valve open; enabled by Controls/valve_switch) ----------------
    # Branch B momentum (legs 6-8). No pump: requires pump_off_time < valve_open_time.
    [branchB_mom]
        type = ADIncompressibleMomentumSPScalarKernel
        enable = false
        variable = 'm2'
        reference_pressure_drop = 'dPB'
        temperatures = 'T6 T7 T8'
        fp = 'fp6 fp7 fp8'
        reference_fp = FLiNaK
        reference_pressure = ${plenum_pressure}
        areas = '${flow_area} ${flow_area} ${flow_area}'
        perimeters = '${flow_perimeter} ${flow_perimeter} ${flow_perimeter}'
        lengths = '${length6} ${length7} ${length8}'
        height_changes = '${height_change6} ${height_change7} ${height_change8}'
        forms_losses = '${forms_loss6} ${forms_loss7} ${forms_loss8}'
        pump_pressures = '0 0 0'
        roughnesses = '${roughness} ${roughness} ${roughness}'
    []
    [m2_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = m2
    []
    # Outflow limiter: outflow above rho*A*max(s,0)/t_lim is relaxed away on tau_flux.
    [branchA_empty]
        type = ParsedODEKernel
        enable = false
        variable = m1
        coupled_variables = 's_a'
        postprocessors = 'rho'
        expression = 'if(m1 < -(rho * A * max(s_a, 0) / t_lim), (m1 + rho * A * max(s_a, 0) / t_lim) / tau_f, 0)'
        constant_names = 'A t_lim tau_f'
        constant_expressions = '${flow_area} ${t_lim} ${tau_flux}'
    []
    [branchB_empty]
        type = ParsedODEKernel
        enable = false
        variable = m2
        coupled_variables = 's_b'
        postprocessors = 'rho'
        expression = 'if(m2 > rho * A * max(s_b, 0) / t_lim, (m2 - rho * A * max(s_b, 0) / t_lim) / tau_f, 0)'
        constant_names = 'A t_lim tau_f'
        constant_expressions = '${flow_area} ${t_lim} ${tau_flux}'
    []
    [junction_drain]
        type = ParsedODEKernel
        enable = false
        variable = m3
        coupled_variables = 'm1 m2'
        expression = 'm3 - m2 + m1'
    []
    [drain_law]
        type = ParsedODEKernel
        enable = false
        variable = Pj
        coupled_variables = 'm3'
        postprocessors = 'valve_open rho'
        expression = 'Pj - P_d - if(m3 > 0, 1, K_b) * K_d / (2 * rho * A_d^2 * max(valve_open, v_min)^2) * m3 * sqrt(m3^2 + m_eps^2)'
        constant_names = 'P_d K_d A_d v_min m_eps K_b'
        constant_expressions = '${P_drain} ${drain_K} ${drain_area} ${v_min} ${m3_eps} ${K_back}'
    []
    # Branch pressure drops (P_out - P_in along the flow): A: dPc = 0 - Pj, B: dPB = Pj - 0
    [dPc_drained]
        type = ParsedODEKernel
        enable = false
        variable = dPc
        coupled_variables = 'Pj'
        expression = 'dPc - (0 - Pj)'
    []
    [dPB_drained]
        type = ParsedODEKernel
        enable = false
        variable = dPB
        coupled_variables = 'Pj'
        expression = 'dPB - (Pj - 0)'
    []
    # Salt inventories: ds_a/dt = m1/(rho A), ds_b/dt = -m2/(rho A)
    [salt_a_open]
        type = ParsedODEKernel
        enable = false
        variable = s_a
        coupled_variables = 'm1'
        postprocessors = 'rho'
        expression = '- m1 / (rho * A)'
        constant_names = 'A'
        constant_expressions = '${flow_area}'
    []
    [salt_a_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = s_a
    []
    [salt_b_open]
        type = ParsedODEKernel
        enable = false
        variable = s_b
        coupled_variables = 'm2'
        postprocessors = 'rho'
        expression = 'm2 / (rho * A)'
        constant_names = 'A'
        constant_expressions = '${flow_area}'
    []
    [salt_b_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = s_b
    []

    # ---------------- energy ----------------
    # Per leg: fluid T, inner wall Twi, outer wall Two (see the leg table in the header).
    # Legs 1-5: Two held at steady_temperature while heated, then loss to room ambient
    # (swapped by Controls/heaters_switch).
    [temp1]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm1'
        inlet_temperature = 'T8'
        outlet_temperature = 'T2'
        wall_temperature = 'Twi1'
        area = ${flow_area}
        fp = 'fp1'
        reference_fp = FLiNaK
        length = ${length1}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h1'
        variable = T1
        heat_transfer_bulk_temperature = node
    []
    [temp1_dt]
        type = ADScalarTimeDerivative
        variable = 'T1'
    []
    [innerwalltemp1]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi1
        mass_flow_rate = m1
        outer_wall_temperature = Two1
        upstream_wall_temperature = Twi8
        downstream_wall_temperature = Twi2
        fluid_temperature = T1
        upstream_fluid_temperature = T8
        downstream_fluid_temperature = T2
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length1}
        upstream_spacing = ${harmonic_length81}
        downstream_spacing = ${harmonic_length12}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h1
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp1_dt]
        type = ADScalarTimeDerivative
        variable = Twi1
    []
    [heatedouterwalltemp1]
        type = ParsedODEKernel
        expression = 'Two1 - ${steady_temperature}'
        variable = Two1
    []
    [unheatedouterwalltemp1]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        enable = false
        T_ambient = ${room_temperature}
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length12}
        htc_ambient = ${ambient_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length1}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length81}
        variable = Two1
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi1
        upstream_wall_temperature = Two8
        downstream_wall_temperature = Two2
    []
    [outerwalltemp1_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = Two1
    []
    [temp2]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm1'
        inlet_temperature = 'T1'
        outlet_temperature = 'T3'
        wall_temperature = 'Twi2'
        area = ${flow_area}
        fp = 'fp2'
        reference_fp = FLiNaK
        length = ${length2}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h2'
        variable = T2
        heat_transfer_bulk_temperature = node
    []
    [temp2_dt]
        type = ADScalarTimeDerivative
        variable = 'T2'
    []
    [innerwalltemp2]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi2
        mass_flow_rate = m1
        outer_wall_temperature = Two2
        upstream_wall_temperature = Twi1
        downstream_wall_temperature = Twi3
        fluid_temperature = T2
        upstream_fluid_temperature = T1
        downstream_fluid_temperature = T3
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length2}
        upstream_spacing = ${harmonic_length12}
        downstream_spacing = ${harmonic_length23}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h2
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp2_dt]
        type = ADScalarTimeDerivative
        variable = Twi2
    []
    [heatedouterwalltemp2]
        type = ParsedODEKernel
        expression = 'Two2 - ${steady_temperature}'
        variable = Two2
    []
    [unheatedouterwalltemp2]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        enable = false
        T_ambient = ${room_temperature}
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length23}
        htc_ambient = ${ambient_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length2}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length12}
        variable = Two2
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi2
        upstream_wall_temperature = Two1
        downstream_wall_temperature = Two3
    []
    [outerwalltemp2_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = Two2
    []
    [temp3]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm1'
        inlet_temperature = 'T2'
        outlet_temperature = 'T4'
        wall_temperature = 'Twi3'
        area = ${flow_area}
        fp = 'fp3'
        reference_fp = FLiNaK
        length = ${length3}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h3'
        variable = T3
        heat_transfer_bulk_temperature = node
    []
    [temp3_dt]
        type = ADScalarTimeDerivative
        variable = 'T3'
    []
    [innerwalltemp3]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi3
        mass_flow_rate = m1
        outer_wall_temperature = Two3
        upstream_wall_temperature = Twi2
        downstream_wall_temperature = Twi4
        fluid_temperature = T3
        upstream_fluid_temperature = T2
        downstream_fluid_temperature = T4
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length3}
        upstream_spacing = ${harmonic_length23}
        downstream_spacing = ${harmonic_length34}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h3
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp3_dt]
        type = ADScalarTimeDerivative
        variable = Twi3
    []
    [heatedouterwalltemp3]
        type = ParsedODEKernel
        expression = 'Two3 - ${steady_temperature}'
        variable = Two3
    []
    [unheatedouterwalltemp3]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        enable = false
        T_ambient = ${room_temperature}
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length34}
        htc_ambient = ${test_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length3}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length23}
        variable = Two3
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi3
        upstream_wall_temperature = Two2
        downstream_wall_temperature = Two4
    []
    [outerwalltemp3_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = Two3
    []
    [temp4]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm1'
        inlet_temperature = 'T3'
        outlet_temperature = 'T5'
        wall_temperature = 'Twi4'
        area = ${flow_area}
        fp = 'fp4'
        reference_fp = FLiNaK
        length = ${length4}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h4'
        variable = T4
        heat_transfer_bulk_temperature = node
    []
    [temp4_dt]
        type = ADScalarTimeDerivative
        variable = 'T4'
    []
    [innerwalltemp4]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi4
        mass_flow_rate = m1
        outer_wall_temperature = Two4
        upstream_wall_temperature = Twi3
        downstream_wall_temperature = Twi5
        fluid_temperature = T4
        upstream_fluid_temperature = T3
        downstream_fluid_temperature = T5
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length4}
        upstream_spacing = ${harmonic_length34}
        downstream_spacing = ${harmonic_length45}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h4
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp4_dt]
        type = ADScalarTimeDerivative
        variable = Twi4
    []
    [heatedouterwalltemp4]
        type = ParsedODEKernel
        expression = 'Two4 - ${steady_temperature}'
        variable = Two4
    []
    [unheatedouterwalltemp4]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        enable = false
        T_ambient = ${room_temperature}
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length45}
        htc_ambient = ${ambient_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length4}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length34}
        variable = Two4
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi4
        upstream_wall_temperature = Two3
        downstream_wall_temperature = Two5
    []
    [outerwalltemp4_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = Two4
    []
    [temp5]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm1'
        inlet_temperature = 'T4'
        outlet_temperature = 'T6'
        wall_temperature = 'Twi5'
        area = ${flow_area}
        fp = 'fp5'
        reference_fp = FLiNaK
        length = ${length5}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h5'
        variable = T5
        heat_transfer_bulk_temperature = node
    []
    [temp5_dt]
        type = ADScalarTimeDerivative
        variable = 'T5'
    []
    [innerwalltemp5]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi5
        mass_flow_rate = m1
        outer_wall_temperature = Two5
        upstream_wall_temperature = Twi4
        downstream_wall_temperature = Twi6
        fluid_temperature = T5
        upstream_fluid_temperature = T4
        downstream_fluid_temperature = T6
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length5}
        upstream_spacing = ${harmonic_length45}
        downstream_spacing = ${harmonic_length56}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h5
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp5_dt]
        type = ADScalarTimeDerivative
        variable = Twi5
    []
    [heatedouterwalltemp5]
        type = ParsedODEKernel
        expression = 'Two5 - ${steady_temperature}'
        variable = Two5
    []
    [unheatedouterwalltemp5]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        enable = false
        T_ambient = ${room_temperature}
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length56}
        htc_ambient = ${ambient_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length5}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length45}
        variable = Two5
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi5
        upstream_wall_temperature = Two4
        downstream_wall_temperature = Two6
    []
    [outerwalltemp5_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = Two5
    []
    [temp6]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm2'
        inlet_temperature = 'T5'
        outlet_temperature = 'T7'
        wall_temperature = 'Twi6'
        area = ${flow_area}
        fp = 'fp6'
        reference_fp = FLiNaK
        length = ${length6}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h6'
        variable = T6
        heat_transfer_bulk_temperature = node
    []
    [temp6_dt]
        type = ADScalarTimeDerivative
        variable = 'T6'
    []
    [innerwalltemp6]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi6
        mass_flow_rate = m2
        outer_wall_temperature = Two6
        upstream_wall_temperature = Twi5
        downstream_wall_temperature = Twi7
        fluid_temperature = T6
        upstream_fluid_temperature = T5
        downstream_fluid_temperature = T7
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length6}
        upstream_spacing = ${harmonic_length56}
        downstream_spacing = ${harmonic_length67}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h6
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp6_dt]
        type = ADScalarTimeDerivative
        variable = Twi6
    []
    [outerwalltemp6]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        T_ambient = ${room_temperature}
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length67}
        htc_ambient = ${ambient_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length6}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length56}
        variable = Two6
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi6
        upstream_wall_temperature = Two5
        downstream_wall_temperature = Two7
    []
    [outerwalltemp6_dt]
        type = ADScalarTimeDerivative
        variable = Two6
    []
    [temp7]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm2'
        inlet_temperature = 'T6'
        outlet_temperature = 'T8'
        wall_temperature = 'Twi7'
        area = ${flow_area}
        fp = 'fp7'
        reference_fp = FLiNaK
        length = ${length7}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h7'
        variable = T7
        heat_transfer_bulk_temperature = node
    []
    [temp7_dt]
        type = ADScalarTimeDerivative
        variable = 'T7'
    []
    [innerwalltemp7]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi7
        mass_flow_rate = m2
        outer_wall_temperature = Two7
        upstream_wall_temperature = Twi6
        downstream_wall_temperature = Twi8
        fluid_temperature = T7
        upstream_fluid_temperature = T6
        downstream_fluid_temperature = T8
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length7}
        upstream_spacing = ${harmonic_length67}
        downstream_spacing = ${harmonic_length78}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h7
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp7_dt]
        type = ADScalarTimeDerivative
        variable = Twi7
    []
    [outerwalltemp7]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        T_ambient = ${room_temperature}
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length78}
        htc_ambient = ${ambient_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length7}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length67}
        variable = Two7
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi7
        upstream_wall_temperature = Two6
        downstream_wall_temperature = Two8
    []
    [outerwalltemp7_dt]
        type = ADScalarTimeDerivative
        variable = Two7
    []
    [temp8]
        type = ADIncompressibleEnergySPScalarKernel
        mass_flow_rate = 'm2'
        inlet_temperature = 'T7'
        outlet_temperature = 'T1'
        wall_temperature = 'Twi8'
        area = ${flow_area}
        fp = 'fp8'
        reference_fp = FLiNaK
        length = ${length8}
        perimeter = '${flow_perimeter}'
        reference_pressure = ${plenum_pressure}
        heat_transfer_coefficient = 'h8'
        variable = T8
        heat_transfer_bulk_temperature = node
    []
    [temp8_dt]
        type = ADScalarTimeDerivative
        variable = 'T8'
    []
    [innerwalltemp8]
        type = ADPipeInnerWallTemperatureScalarKernel
        variable = Twi8
        mass_flow_rate = m2
        outer_wall_temperature = Two8
        upstream_wall_temperature = Twi7
        downstream_wall_temperature = Twi1
        fluid_temperature = T8
        upstream_fluid_temperature = T7
        downstream_fluid_temperature = T1
        solid_properties = SS316
        wetted_perimeter = ${flow_perimeter}
        area = ${wall_area_inner}
        interface_perimeter = ${wall_mid_perimeter}
        wall_thickness = ${wall_thickness}
        length = ${length8}
        upstream_spacing = ${harmonic_length78}
        downstream_spacing = ${harmonic_length81}
        upstream_area = ${wall_area_inner}
        downstream_area = ${wall_area_inner}
        heat_transfer_coefficient = h8
        heat_transfer_bulk_temperature = node
    []
    [innerwalltemp8_dt]
        type = ADScalarTimeDerivative
        variable = Twi8
    []
    [outerwalltemp8]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
        T_ambient = leg8_ambientT
        ambient_perimeter = ${wall_outer_perimeter}
        area = ${wall_area_outer}
        downstream_area = ${wall_area_outer}
        downstream_spacing = ${harmonic_length81}
        htc_ambient = ${ambient_HTC}
        interface_perimeter = ${wall_mid_perimeter}
        length = ${length8}
        solid_properties = SS316
        upstream_area = ${wall_area_outer}
        upstream_spacing = ${harmonic_length78}
        variable = Two8
        wall_thickness = ${wall_thickness}
        inner_wall_temperature = Twi8
        upstream_wall_temperature = Two7
        downstream_wall_temperature = Two1
    []
    [outerwalltemp8_dt]
        type = ADScalarTimeDerivative
        variable = Two8
    []
[]

[FunctorMaterials]
    [h1]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m1
        fluid_properties = fp1
        reference_fp = FLiNaK
        T_fluid = T1
        T_fluid_inlet = T8
        T_fluid_outlet = T2
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
    [h2]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m1
        fluid_properties = fp2
        reference_fp = FLiNaK
        T_fluid = T2
        T_fluid_inlet = T1
        T_fluid_outlet = T3
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
    [h3]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m1
        fluid_properties = fp3
        reference_fp = FLiNaK
        T_fluid = T3
        T_fluid_inlet = T2
        T_fluid_outlet = T4
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
    [h4]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m1
        fluid_properties = fp4
        reference_fp = FLiNaK
        T_fluid = T4
        T_fluid_inlet = T3
        T_fluid_outlet = T5
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
    [h5]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m1
        fluid_properties = fp5
        reference_fp = FLiNaK
        T_fluid = T5
        T_fluid_inlet = T4
        T_fluid_outlet = T6
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
    [h6]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m2
        fluid_properties = fp6
        reference_fp = FLiNaK
        T_fluid = T6
        T_fluid_inlet = T5
        T_fluid_outlet = T7
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
    [h7]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m2
        fluid_properties = fp7
        reference_fp = FLiNaK
        T_fluid = T7
        T_fluid_inlet = T6
        T_fluid_outlet = T8
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
    [h8]
        type = ADDittusBoelterHTCFunctorMaterial
        mass_flow_rate = m2
        fluid_properties = fp8
        reference_fp = FLiNaK
        T_fluid = T8
        T_fluid_inlet = T7
        T_fluid_outlet = T1
        reference_pressure = ${plenum_pressure}
        flow_area = ${flow_area}
        wetted_perimeter = ${flow_perimeter}
    []
[]

[Postprocessors]
    [mdot1]
        type = ScalarVariable
        variable = m1
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [mdot2]
        type = ScalarVariable
        variable = m2
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp1]
        type = ScalarVariable
        variable = T1
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp2]
        type = ScalarVariable
        variable = T2
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp3]
        type = ScalarVariable
        variable = T3
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp4]
        type = ScalarVariable
        variable = T4
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp5]
        type = ScalarVariable
        variable = T5
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp6]
        type = ScalarVariable
        variable = T6
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp7]
        type = ScalarVariable
        variable = T7
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [temp8]
        type = ScalarVariable
        variable = T8
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [mintemp]
        type = ParsedPostprocessor
        expression = 'min(temp1,min(temp2,min(temp3,min(temp4,min(temp5,min(temp6,min(temp7,temp8)))))))'
        pp_names = 'temp1 temp2 temp3 temp4 temp5 temp6 temp7 temp8'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [maxtemp]
        type = ParsedPostprocessor
        expression = 'max(temp1,max(temp2,max(temp3,max(temp4,max(temp5,max(temp6,max(temp7,temp8)))))))'
        pp_names = 'temp1 temp2 temp3 temp4 temp5 temp6 temp7 temp8'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [avetemp]
        type = ParsedPostprocessor
        expression = '(maxtemp+mintemp)/2'
        pp_names = 'maxtemp mintemp'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    # Salt density used by the drain-regime kernels
    [rho]
        type = ParsedPostprocessor
        expression = '-0.73*avetemp+2729'
        pp_names = 'avetemp'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [flowrateLPM]
        type = ParsedPostprocessor
        expression = 'mdot1/rho*1000*60'
        pp_names = 'mdot1 rho'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [valve_open]
        type = FunctionValuePostprocessor
        function = valve_open_fn
        execute_on = 'INITIAL TIMESTEP_BEGIN'
    []
    [gas_open]
        type = FunctionValuePostprocessor
        function = gas_open_fn
        execute_on = 'INITIAL TIMESTEP_BEGIN'
    []
    # Salt lengths and fill fractions are executed on LINEAR (before every residual
    # evaluation, including PJFNK's matrix-free products), so the head and the
    # friction/inertia blending are implicit in s. With a lagged head the branch A/B
    # U-tube mode is unstable for omega*dt > 2 near the end of the drain.
    [len_a]
        type = ScalarVariable
        variable = s_a
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
    []
    [len_b]
        type = ScalarVariable
        variable = s_b
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
    []
    [phi1_pp]
        type = ParsedPostprocessor
        pp_names = 'len_a'
        expression = 'max(0, min(1, (len_a - ${slo1}) / ${length1}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [phi2_pp]
        type = ParsedPostprocessor
        pp_names = 'len_a'
        expression = 'max(0, min(1, (len_a - ${slo2}) / ${length2}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [phi3_pp]
        type = ParsedPostprocessor
        pp_names = 'len_a'
        expression = 'max(0, min(1, (len_a - ${slo3}) / ${length3}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [phi4_pp]
        type = ParsedPostprocessor
        pp_names = 'len_a'
        expression = 'max(0, min(1, (len_a - ${slo4}) / ${length4}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [phi5_pp]
        type = ParsedPostprocessor
        pp_names = 'len_a'
        expression = 'max(0, min(1, (len_a - ${slo5}) / ${length5}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [phi6_pp]
        type = ParsedPostprocessor
        pp_names = 'len_b'
        expression = 'max(0, min(1, (len_b - ${slo6}) / ${length6}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [phi7_pp]
        type = ParsedPostprocessor
        pp_names = 'len_b'
        expression = 'max(0, min(1, (len_b - ${slo7}) / ${length7}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [phi8_pp]
        type = ParsedPostprocessor
        pp_names = 'len_b'
        expression = 'max(0, min(1, (len_b - ${slo8}) / ${length8}))'
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    # Free-surface elevations above the drain port [m]
    [z_a]
        type = ParsedPostprocessor
        pp_names = 'len_a'
        expression = 'if(len_a < 0, len_a, if(len_a < ${slo2}, ${zlo1} + (len_a - ${slo1}) / ${length1} * (${zhi1} - ${zlo1}), if(len_a < ${slo3}, ${zlo2} + (len_a - ${slo2}) / ${length2} * (${zhi2} - ${zlo2}), if(len_a < ${slo4}, ${zlo3} + (len_a - ${slo3}) / ${length3} * (${zhi3} - ${zlo3}), if(len_a < ${slo5}, ${zlo4} + (len_a - ${slo4}) / ${length4} * (${zhi4} - ${zlo4}), if(len_a <= ${s_full_a}, ${zlo5} + (len_a - ${slo5}) / ${length5} * (${zhi5} - ${zlo5}), ${z_top} + len_a - ${s_full_a}))))))'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [z_b]
        type = ParsedPostprocessor
        pp_names = 'len_b'
        expression = 'if(len_b < 0, len_b, if(len_b < ${slo7}, ${zlo8} + (len_b - ${slo8}) / ${length8} * (${zhi8} - ${zlo8}), if(len_b < ${slo6}, ${zlo7} + (len_b - ${slo7}) / ${length7} * (${zhi7} - ${zlo7}), if(len_b <= ${s_full_b}, ${zlo6} + (len_b - ${slo6}) / ${length6} * (${zhi6} - ${zlo6}), ${z_top} + len_b - ${s_full_b}))))'
        execute_on = 'INITIAL TIMESTEP_END'
    []

    # ---- drain step limiter: no leg fill fraction changes by more than dphi_max per step ----
    # Salt-length rates [m/s]; zero while the valve is closed.
    [len_rate_a]
        type = ParsedPostprocessor
        pp_names = 'gas_open mdot1 rho'
        expression = 'gas_open * mdot1 / (rho * ${flow_area})'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [len_rate_b]
        type = ParsedPostprocessor
        pp_names = 'gas_open mdot2 rho'
        expression = '-gas_open * mdot2 / (rho * ${flow_area})'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    # Allowed salt-length change per step. Inside leg i, moving toward a leg boundary at
    # distance d with leg j beyond it: ds_max = dphi_max*L_i if d > dphi_max*L_i, else
    # d + dphi_max*L_j. Beyond the drain port the allowance is ds_overdrain.
    [ds_max_a]
        type = ParsedPostprocessor
        pp_names = 'len_a len_rate_a'
        expression = 'if(len_a >= ${slo1} & len_a < ${slo2}, if(len_rate_a < 0, if(len_a - ${slo1} > ${dphi_max} * ${length1}, ${dphi_max} * ${length1}, len_a - ${slo1} + ${ds_overdrain}), if(${slo2} - len_a > ${dphi_max} * ${length1}, ${dphi_max} * ${length1}, ${slo2} - len_a + ${dphi_max} * ${length2})), 0) + if(len_a >= ${slo2} & len_a < ${slo3}, if(len_rate_a < 0, if(len_a - ${slo2} > ${dphi_max} * ${length2}, ${dphi_max} * ${length2}, len_a - ${slo2} + ${dphi_max} * ${length1}), if(${slo3} - len_a > ${dphi_max} * ${length2}, ${dphi_max} * ${length2}, ${slo3} - len_a + ${dphi_max} * ${length3})), 0) + if(len_a >= ${slo3} & len_a < ${slo4}, if(len_rate_a < 0, if(len_a - ${slo3} > ${dphi_max} * ${length3}, ${dphi_max} * ${length3}, len_a - ${slo3} + ${dphi_max} * ${length2}), if(${slo4} - len_a > ${dphi_max} * ${length3}, ${dphi_max} * ${length3}, ${slo4} - len_a + ${dphi_max} * ${length4})), 0) + if(len_a >= ${slo4} & len_a < ${slo5}, if(len_rate_a < 0, if(len_a - ${slo4} > ${dphi_max} * ${length4}, ${dphi_max} * ${length4}, len_a - ${slo4} + ${dphi_max} * ${length3}), if(${slo5} - len_a > ${dphi_max} * ${length4}, ${dphi_max} * ${length4}, ${slo5} - len_a + ${dphi_max} * ${length5})), 0) + if(len_a >= ${slo5} & len_a <= ${s_full_a}, if(len_rate_a < 0, if(len_a - ${slo5} > ${dphi_max} * ${length5}, ${dphi_max} * ${length5}, len_a - ${slo5} + ${dphi_max} * ${length4}), ${dphi_max} * ${length5}), 0) + if(len_a < 0 | len_a > ${s_full_a}, ${ds_overdrain}, 0)'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [ds_max_b]
        type = ParsedPostprocessor
        pp_names = 'len_b len_rate_b'
        expression = 'if(len_b >= ${slo8} & len_b < ${slo7}, if(len_rate_b < 0, if(len_b - ${slo8} > ${dphi_max} * ${length8}, ${dphi_max} * ${length8}, len_b - ${slo8} + ${ds_overdrain}), if(${slo7} - len_b > ${dphi_max} * ${length8}, ${dphi_max} * ${length8}, ${slo7} - len_b + ${dphi_max} * ${length7})), 0) + if(len_b >= ${slo7} & len_b < ${slo6}, if(len_rate_b < 0, if(len_b - ${slo7} > ${dphi_max} * ${length7}, ${dphi_max} * ${length7}, len_b - ${slo7} + ${dphi_max} * ${length8}), if(${slo6} - len_b > ${dphi_max} * ${length7}, ${dphi_max} * ${length7}, ${slo6} - len_b + ${dphi_max} * ${length6})), 0) + if(len_b >= ${slo6} & len_b <= ${s_full_b}, if(len_rate_b < 0, if(len_b - ${slo6} > ${dphi_max} * ${length6}, ${dphi_max} * ${length6}, len_b - ${slo6} + ${dphi_max} * ${length7}), ${dphi_max} * ${length6}), 0) + if(len_b < 0 | len_b > ${s_full_b}, ${ds_overdrain}, 0)'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [dt_level]
        type = ParsedPostprocessor
        pp_names = 'ds_max_a ds_max_b len_rate_a len_rate_b'
        expression = 'min(ds_max_a / max(abs(len_rate_a), 1e-9), ds_max_b / max(abs(len_rate_b), 1e-9))'
        execute_on = 'INITIAL TIMESTEP_END'
    []
[]

[Preconditioning]
    [smp]
        type = SMP
        full = true
    []
[]

[Executioner]
    type = Transient
    # PJFNK is required: the AD Jacobian lacks some momentum coupling terms and the
    # dependence of the fill fractions on s; the matrix-free products recover both.
    solve_type = 'PJFNK'
    petsc_options_iname = '-pc_type -pc_factor_shift_type'
    petsc_options_value = ' lu       NONZERO'
    automatic_scaling = true
    compute_scaling_once = false
    nl_rel_tol = 1e-10
    nl_abs_tol = 1e-8
    nl_max_its = 25
    start_time = 0
    end_time = 74000
    dtmax = ${dt_max}
    dtmin = 1e-4
    # The smallest dt of the steppers is used.
    [TimeSteppers]
        [event_refined]
            type = FunctionDT
            function = dt_fn
            min_dt = ${fparse dt_min/100}
        []
        [event_times]
            type = TimeSequenceStepper
            time_sequence = '${pump_off_time} ${heater_off_time}'
        []
        [level_limited]
            type = PostprocessorDT
            postprocessor = dt_level
            dt = ${dt_min}
        []
    []
[]

[Outputs]
    [out]
        type = CSV
        execute_on = 'TIMESTEP_END'
    []
[]