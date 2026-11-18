# MSTTE FLiNaK loop: pump coastdown and gravity drain (two-branch model).
#
# Units: SI (m, s, kg, Pa, K, W). Temperatures in the output are in K.
#
# The loop starts at steady state with the pump running and legs 1-5 held at
# steady_temperature by PID-controlled heaters. At pump_off_time the pump head coasts
# down and the salt starts draining by gravity through the stopped pump into the open
# tank; argon cover gas replaces it. At heater_off_time the heaters switch off.
#
# Hydraulics
#   Before the drain: closed loop, m1 = m2, m3 = 0.
#   Draining: the loop is cut at the top (z_top) into two branches that share the
#   junction gauge pressure Pj (relative to the tank gas) and exchange salt over the top
#   (m_top, while the donor branch is full at the top):
#     branch A = legs 1-5,    flow m1 (+ = junction -> top, m1 < 0 while draining)
#     branch B = legs 8, 7, 6, flow m2 (+ = top -> junction)
#     drain flow m3 = m2 - m1; Pj follows from the drain-path loss law (drain_law).
#   Salt inventory of each branch is s = salt volume / flow_area [m], measured along
#   the branch from the drain port. Leg fill fractions phi_i = clip((s - slo_i)/L_i, 0, 1)
#   blend FLiNaK -> argon in fp1..fp8. The cover-gas plenum pressure Ptop is the outlet
#   pressure of branch A and the inlet pressure of branch B.
#   Momentum kernels: v = m/(rho_ref A); reference_pressure_drop = P_out - P_in along the flow.
#
# Requires an application build providing ADIncompressibleMomentumSPScalarKernel and
# ADCoupledPressureIncompressibleMomentumSPScalarKernel with a vector 'fp' (one fluid-property
# object per leg), ADIncompressibleEnergySPScalarKernel and ADPipeInnerWallTemperatureScalarKernel
# with use_fluid_node_temp, and BlendedFluidProperties.
# Requires the data file furnace_ambient.csv (leg-8 furnace ambient temperature).
#
# Legs (closed-loop flow order 1 -> 8; the drain port is between legs 8 and 1, z = 0):
#   1  up, 5 deg incline, contains the HIS   PID heater
#   2  vertical up                           PID heater
#   3  vertical up, test section             PID heater (test_HTC to ambient)
#   4  vertical up                           PID heater
#   5  up, 5 deg incline, to z_top           PID heater
#   6  vertical down                         no heater, room ambient
#   7  down, 5 deg incline                   no heater, room ambient
#   8  down to the drain port, pump          no heater, furnace ambient (furnace_ambient.csv)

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
z_top = ${zhi5} # highest point of the loop
# Axial wall-conduction spacing between neighbouring leg centres [m]
harmonic_length12 = '${fparse length1/2 + length2/2}'
harmonic_length23 = '${fparse length2/2 + length3/2}'
harmonic_length34 = '${fparse length3/2 + length4/2}'
harmonic_length45 = '${fparse length4/2 + length5/2}'
harmonic_length56 = '${fparse length5/2 + length6/2}'
harmonic_length67 = '${fparse length6/2 + length7/2}'
# Extra axial conduction length through the insulation between leg 8 (furnace) and legs 7 and 1
insul_extra = 2.0 # [m]
harmonic_length78 = '${fparse length7/2 + length8/2 + insul_extra}'
harmonic_length81 = '${fparse length8/2 + length1/2 + insul_extra}'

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
steady_temperature = ${fparse 550.0+273.15}          # [K] initial salt/wall temperature; heater setpoint
rho_salt_ref = ${fparse 2729.0-0.73*(550.0+273.15)}  # [kg/m3] FLiNaK density at steady_temperature
room_temperature = 293.15 # [K] ambient for legs 1-7
ambient_HTC = 1.5         # [W/m2-K] outer wall to ambient
test_HTC = 6.0            # [W/m2-K] outer wall to ambient, test section (leg 3)
# Legs 6 and 7 have no heater. Until heater_off_time their effective loss to ambient is reduced
# (fitted to the measured wall temperatures); afterwards they use ambient_HTC.
ambient_HTC_6_hot = 0.05  # [W/m2-K]
ambient_HTC_7_hot = 0.35  # [W/m2-K]

# ---- heaters on legs 1-5: PID controller with a power limit ----
# Outer-wall heat flux [W/m2] = clip(u, 0, heater_qmax) (heaters cannot cool), with
#   e = T_set - Two,   u = Kp (e + I - Td (Two - Tf)/tau_f)
#   dI/dt = e/Ti + (clip(u) - u)/(Kp Tt)   (integral with back-calculation anti-windup)
#   tau_f dTf/dt = Two - Tf                (filtered measurement; derivative acts on the measurement)
# The controller measures the local outer-wall temperature. The integral is frozen after heater_off_time.
# heater_qmax is the fitted parameter (it must exceed the ~1100 W/m2 needed to hold the setpoint
# before the trip); the other gains have little effect on the results.
heater_setpoint = ${steady_temperature} # [K]
heater_Kp = 1000.0   # [W/m2-K] proportional gain
heater_Ti = 300.0    # [s] integral time
heater_Td = 5.0      # [s] derivative time
heater_tau_f = 1.0   # [s] derivative filter time constant
heater_Tt = 50.0     # [s] anti-windup tracking time
heater_qmax = 1250.0 # [W/m2] maximum heater flux
heater_q0 = 1070.0   # [W/m2] heater flux at t = 0; sets the initial integral state I = q0/Kp

# ---- event schedule ----
pump_off_time = 7200.0                # [s] pump trips
heater_off_time = 13000.0             # [s] heaters on legs 1-5 switch off
drain_start_time = ${pump_off_time}   # [s] drain starts with the pump trip (no valve)
# Pump head after the trip: dP = steady_pump_gain / (1 + (t - pump_off_time)/pump_tau)^2.
# The real rundown time is not known; pump_tau is a placeholder.
pump_tau = 5.0                        # [s]

# ---- drain path through the stopped pump to the open tank ----
# Pj - P_drain = K/(2 rho A_d^2) m3|m3|, the same for either flow direction. The experimental
# drain time is not known; K = 1e4 gives a ~300 s drain.
drain_diameter = ${fparse inner_diameter}
drain_area = ${fparse pi/4.0*drain_diameter^2}
drain_K = 1.0e4   # [-] loss coefficient referred to drain_area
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
# Argon density is independent of temperature (ideal gas at T_argon_ref), so argon buoyancy is
# neglected: with rho_Ar(T), ~1 Pa differences between the gas columns of the empty branches
# would drive large flows through their tiny inertance.
T_argon_ref = ${steady_temperature}
rho_argon_ref = ${fparse plenum_pressure/(208.13*T_argon_ref)}
g_kernel = 9.80665 # [m/s2] same as the momentum kernels' default g
# The drain exits at z = 0 into a gas space at the cover-gas pressure, so the exit gauge pressure
# is the argon column z_top. This makes the empty loop an exact equilibrium.
P_drain = ${fparse rho_argon_ref*g_kernel*z_top}
head_closed = ${fparse rho_salt_ref*g_kernel*z_top} # [Pa] Pj and dPB before the drain

# ---- salt transfer over the top between the branches ----
# While one branch is full at the top it hands its flow to the other: m_top = m1 when branch A is
# full and flowing up (m1 > 0), or when branch B is full and A flows down (m1 < 0). The "full"
# weight ramps from 0 to 1 over the last top_blend of each branch's salt length.
top_blend = 2.0e-3 # [m]
m_top_eps = 1.0e-6 # [kg/s] smoothing of the sign of m1

# ---- outflow limiter: a branch cannot lose more salt than it holds ----
# Outflow above rho A max(s, 0)/t_lim is removed by a stiff penalty with time constant tau_flux.
# The penalty must be stiff: with tau_flux = 0.01 s a small residual force sustained a leak that
# drove s negative.
t_lim = 0.1       # [s]
tau_flux = 1.0e-8 # [s]

# ---- cover-gas plenum ----
# Ptop is the plenum gauge pressure relative to the tank gas. Isothermal ideal-gas inventory
# G = (P_gas + Ptop) V_gas, with V_gas = V_plenum + flow_area (empty length of branches A and B):
#   dG/dt = R T (mdot_MFC,excess - C_vent Ptop)
# The baseline MFC flow is vented before the drain; only the excess over it enters the balance.
# The vent is a linear conductance C_vent that passes flow in both directions. Its value is not
# known. The data only bound it: CM-03 changes by <~ 2 torr (~270 Pa) for a 0.4 SLPM change in
# MFC-01, so C_vent >~ 4.5e-8 kg/s/Pa (plenum time constant <~ 0.4 s).
V_plenum = ${fparse 178.46*0.0254^3}               # [m3] plenum volume (178.46 in^3)
plenum_gas_pressure = ${fparse 657.0*133.322}      # [Pa] measured plenum pressure (657 torr), taken as absolute
T_plenum_gas = ${steady_temperature}               # [K]
R_argon = 208.13                                   # [J/kg-K]
C_vent = 1.0e-7                                    # [kg/s/Pa]
# Excess MFC flow (trapezoid fitted to MFC-01): baseline mfc_base rises to mfc_peak, held for
# mfc_duration, starting mfc_delay after the drain starts.
mfc_base = 0.10      # [SLPM]
mfc_peak = 0.50      # [SLPM]
mfc_delay = 0.0      # [s]
mfc_ramp = 30.0      # [s]
mfc_duration = 270.0 # [s]
slpm_to_kgs = ${fparse 1.0e-3/60.0*101325.0/(R_argon*273.15)} # [kg/s per SLPM] argon at 273.15 K, 101325 Pa
mfc_t1 = ${fparse drain_start_time + mfc_delay}
mfc_t2 = ${fparse mfc_t1 + mfc_ramp}
mfc_t3 = ${fparse mfc_t2 + mfc_duration}
mfc_t4 = ${fparse mfc_t3 + mfc_ramp}

# ---- time stepping ----
# Controls run at TIMESTEP_BEGIN with t = end of the step being solved; event_tol makes the step
# ending exactly on an event use the pre-event configuration.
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
    [loop_closed_fn]
        type = ParsedFunction
        expression = 'if(t < t_open + tol, 1, 0)'
        symbol_names = 't_open tol'
        symbol_values = '${drain_start_time} ${event_tol}'
    []
    [drain_active_fn]
        type = ParsedFunction
        expression = 'if(t < t_open + tol, 0, 1)'
        symbol_names = 't_open tol'
        symbol_values = '${drain_start_time} ${event_tol}'
    []
    # Pump pressure rise [Pa]: constant until the trip, then a hyperbolic coastdown
    [pump_head_fn]
        type = ParsedFunction
        expression = 'gain / (1 + max(t - t_pump - tol, 0) / max(tau, 1e-6))^2'
        symbol_names = 'gain t_pump tol tau'
        symbol_values = '${steady_pump_gain} ${pump_off_time} ${event_tol} ${pump_tau}'
    []
    [htc_6_fn]
        type = ParsedFunction
        expression = 'if(t < t_off + tol, h_hot, h_cold)'
        symbol_names = 't_off tol h_hot h_cold'
        symbol_values = '${heater_off_time} ${event_tol} ${ambient_HTC_6_hot} ${ambient_HTC}'
    []
    [htc_7_fn]
        type = ParsedFunction
        expression = 'if(t < t_off + tol, h_hot, h_cold)'
        symbol_names = 't_off tol h_hot h_cold'
        symbol_values = '${heater_off_time} ${event_tol} ${ambient_HTC_7_hot} ${ambient_HTC}'
    []
    [dt_fn]
        type = ParsedFunction
        expression = 'min(dtmax, dtmin + slope * min(abs(t), min(abs(t - t_pump), abs(t - t_heat))))'
        symbol_names = 't_pump t_heat dtmin dtmax slope'
        symbol_values = '${pump_off_time} ${heater_off_time} ${dt_min} ${dt_max} ${dt_slope}'
    []
    # Argon property functions: x = temperature [K], y = pressure [Pa]. The pressure is clamped
    # against wild trial values.
    [Argon_rho]
        type = ParsedFunction
        expression = 'max(y, 1.0e3) / (208.13 * T_ref)'
        symbol_names = 'T_ref'
        symbol_values = '${T_argon_ref}'
    []
    [Argon_cp]
        type = ParsedFunction
        expression = '520.3' # [J/kg-K] 5/2 R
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
    # Argon mass flow supplied by the MFC above its baseline [kg/s]
    [mfc_excess_fn]
        type = PiecewiseLinear
        x = '0 ${mfc_t1} ${mfc_t2} ${mfc_t3} ${mfc_t4}'
        y = '0 0 ${fparse (mfc_peak-mfc_base)*slpm_to_kgs} ${fparse (mfc_peak-mfc_base)*slpm_to_kgs} 0'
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
        enable_objects = 'ScalarKernels::heater1 ScalarKernels::heater2 ScalarKernels::heater3
                          ScalarKernels::heater4 ScalarKernels::heater5'
        reverse_on_false = true
        execute_on = 'INITIAL TIMESTEP_BEGIN'
    []
    [drain_switch]
        type = ConditionalFunctionEnableControl
        conditional_function = loop_closed_fn
        enable_objects = 'ScalarKernels::CA_leg_pump ScalarKernels::CA_leg_dt
                          ScalarKernels::junction_closed ScalarKernels::drain_closed
                          ScalarKernels::Pj_closed ScalarKernels::dPB_closed
                          ScalarKernels::salt_a_closed ScalarKernels::salt_b_closed
                          ScalarKernels::G_closed ScalarKernels::Ptop_closed'
        disable_objects = 'ScalarKernels::branchB_mom ScalarKernels::m2_dt
                           ScalarKernels::branchA_empty ScalarKernels::branchB_empty
                           ScalarKernels::junction_drain ScalarKernels::drain_law
                           ScalarKernels::dPc_drained ScalarKernels::dPB_drained
                           ScalarKernels::salt_a_open ScalarKernels::salt_a_dt
                           ScalarKernels::salt_b_open ScalarKernels::salt_b_dt
                           ScalarKernels::G_dt ScalarKernels::G_balance ScalarKernels::Ptop_drained'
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
    [G]
        family = SCALAR
        initial_condition = ${fparse plenum_gas_pressure*V_plenum}
    []
    [Ptop]
        family = SCALAR
        initial_condition = 0.0
    []
    [Ih1]
        family = SCALAR
        initial_condition = ${fparse heater_q0/heater_Kp}
    []
    [Tfh1]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Ih2]
        family = SCALAR
        initial_condition = ${fparse heater_q0/heater_Kp}
    []
    [Tfh2]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Ih3]
        family = SCALAR
        initial_condition = ${fparse heater_q0/heater_Kp}
    []
    [Tfh3]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Ih4]
        family = SCALAR
        initial_condition = ${fparse heater_q0/heater_Kp}
    []
    [Tfh4]
        family = SCALAR
        initial_condition = ${steady_temperature}
    []
    [Ih5]
        family = SCALAR
        initial_condition = ${fparse heater_q0/heater_Kp}
    []
    [Tfh5]
        family = SCALAR
        initial_condition = ${steady_temperature}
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

    # ---------------- closed-loop regime (before the drain) ----------------
    # Legs 6-8 momentum is solved for dPc; m2 = m1, m3 = 0; Pj, dPB, G, Ptop and the inventories are pinned.
    [CA_leg_pump]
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
        pump_pressures = '0 0 pump_head_fn'
        roughnesses = '${roughness} ${roughness} ${roughness}'
    []
    [CA_leg_dt]
        type = CoupledODETimeDerivative
        v = 'm2'
        variable = 'dPc'
    []
    [junction_closed]
        type = ParsedODEKernel
        expression = 'm1 - m2'
        variable = m2
        coupled_variables = m1
    []
    [drain_closed]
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
    [G_closed]
        type = ParsedODEKernel
        variable = G
        expression = 'G - ${fparse plenum_gas_pressure*V_plenum}'
    []
    [Ptop_closed]
        type = ParsedODEKernel
        variable = Ptop
        expression = 'Ptop'
    []

    # ---------------- two-branch regime (draining; enabled by Controls/drain_switch) ----------------
    # Branch B momentum (legs 6-8). The pump head coasts down from pump_off_time.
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
        pump_pressures = '0 0 pump_head_fn'
        roughnesses = '${roughness} ${roughness} ${roughness}'
    []
    [m2_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = m2
    []
    # Outflow limiters: outflow above rho A max(s, 0)/t_lim is penalised (see tau_flux)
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
        postprocessors = 'rho'
        expression = 'Pj - P_d - K_d / (2 * rho * A_d^2) * m3 * sqrt(m3^2 + m_eps^2)'
        constant_names = 'P_d K_d A_d m_eps'
        constant_expressions = '${P_drain} ${drain_K} ${drain_area} ${m3_eps}'
    []
    # Branch pressure drops (P_out - P_in along the flow): A: dPc = Ptop - Pj, B: dPB = Pj - Ptop
    [dPc_drained]
        type = ParsedODEKernel
        enable = false
        variable = dPc
        coupled_variables = 'Pj Ptop'
        expression = 'dPc - (Ptop - Pj)'
    []
    [dPB_drained]
        type = ParsedODEKernel
        enable = false
        variable = dPB
        coupled_variables = 'Pj Ptop'
        expression = 'dPB - (Pj - Ptop)'
    []
    # Cover-gas plenum: dG/dt = R T (mdot_MFC,excess - C_vent Ptop), Ptop = G/V_gas - P_gas
    [G_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = G
    []
    [G_balance]
        type = ParsedODEKernel
        enable = false
        variable = G
        coupled_variables = 'Ptop s_a s_b'
        postprocessors = 'mfc_excess_mdot'
        expression = 'R * T * (C_v * Ptop - mfc_excess_mdot)'
        constant_names = 'R T C_v'
        constant_expressions = '${R_argon} ${T_plenum_gas} ${C_vent}'
    []
    [Ptop_drained]
        type = ParsedODEKernel
        enable = false
        variable = Ptop
        coupled_variables = 'G s_a s_b'
        expression = 'Ptop - (G / (V_pl + A * (sfa - min(max(s_a, 0), sfa)) + A * (sfb - min(max(s_b, 0), sfb))) - P_g)'
        constant_names = 'P_g V_pl A sfa sfb'
        constant_expressions = '${plenum_gas_pressure} ${V_plenum} ${flow_area} ${s_full_a} ${s_full_b}'
    []
    # Salt inventories: ds_a/dt = -(m1 - m_top)/(rho A), ds_b/dt = (m2 - m_top)/(rho A), so the
    # total changes by -m3/(rho A). m_top is the salt handed over the top (see top_blend).
    [salt_a_open]
        type = ParsedODEKernel
        enable = false
        variable = s_a
        coupled_variables = 'm1 s_b'
        postprocessors = 'rho'
        expression = '-(m1 - (m1 * (0.5 * (1 + m1 / sqrt(m1^2 + e_t^2)) * min(max((s_a - (sfa - d_t)) / d_t, 0), 1) + 0.5 * (1 - m1 / sqrt(m1^2 + e_t^2)) * min(max((s_b - (sfb - d_t)) / d_t, 0), 1)))) / (rho * A)'
        constant_names = 'A sfa sfb d_t e_t'
        constant_expressions = '${flow_area} ${s_full_a} ${s_full_b} ${top_blend} ${m_top_eps}'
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
        coupled_variables = 'm1 m2 s_a'
        postprocessors = 'rho'
        expression = '(m2 - (m1 * (0.5 * (1 + m1 / sqrt(m1^2 + e_t^2)) * min(max((s_a - (sfa - d_t)) / d_t, 0), 1) + 0.5 * (1 - m1 / sqrt(m1^2 + e_t^2)) * min(max((s_b - (sfb - d_t)) / d_t, 0), 1)))) / (rho * A)'
        constant_names = 'A sfa sfb d_t e_t'
        constant_expressions = '${flow_area} ${s_full_a} ${s_full_b} ${top_blend} ${m_top_eps}'
    []
    [salt_b_dt]
        type = ADScalarTimeDerivative
        enable = false
        variable = s_b
    []

    # ---------------- energy ----------------
    # Per leg: fluid T, inner wall Twi, outer wall Two (see the leg table in the header).
    # Legs 1-5: PID heater (heaterN kernel, switched off by Controls/heaters_switch) plus
    # loss to ambient through the outer-wall kernel.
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
        use_fluid_node_temp = true
    []
    [innerwalltemp1_dt]
        type = ADScalarTimeDerivative
        variable = Twi1
    []
    # PID heater source in the outer-wall equation: -q P_outer/(rho cp A_outer) [K/s], with the
    # ThermalSS316Properties correlations for rho and cp. Ih: integral state; Tfh: filtered Two.
    [heater1]
        type = ParsedODEKernel
        variable = Two1
        coupled_variables = 'Ih1 Tfh1'
        expression = '-max(0, min(qmax, Kp * ((Tset - Two1) + Ih1 - Td * (Two1 - Tfh1) / tauf))) * Po / ((-4.454e-5 * Two1^2 - 0.4297 * Two1 + 8089.4) * (0.1816 * Two1 + 428.46) * Ao)'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Ih1_dt]
        type = ADScalarTimeDerivative
        variable = Ih1
    []
    [Ih1_rhs]
        type = ParsedODEKernel
        variable = Ih1
        coupled_variables = 'Two1 Tfh1'
        postprocessors = 'heater_on'
        expression = '-heater_on * ((Tset - Two1) / Ti + (max(0, min(qmax, Kp * ((Tset - Two1) + Ih1 - Td * (Two1 - Tfh1) / tauf))) - (Kp * ((Tset - Two1) + Ih1 - Td * (Two1 - Tfh1) / tauf))) / (Kp * Tt))'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Tfh1_dt]
        type = ADScalarTimeDerivative
        variable = Tfh1
    []
    [Tfh1_rhs]
        type = ParsedODEKernel
        variable = Tfh1
        coupled_variables = 'Two1'
        expression = '-(Two1 - Tfh1) / tauf'
        constant_names = 'tauf'
        constant_expressions = '${heater_tau_f}'
    []
    [outerwalltemp1]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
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
        use_fluid_node_temp = true
    []
    [innerwalltemp2_dt]
        type = ADScalarTimeDerivative
        variable = Twi2
    []
    [heater2]
        type = ParsedODEKernel
        variable = Two2
        coupled_variables = 'Ih2 Tfh2'
        expression = '-max(0, min(qmax, Kp * ((Tset - Two2) + Ih2 - Td * (Two2 - Tfh2) / tauf))) * Po / ((-4.454e-5 * Two2^2 - 0.4297 * Two2 + 8089.4) * (0.1816 * Two2 + 428.46) * Ao)'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Ih2_dt]
        type = ADScalarTimeDerivative
        variable = Ih2
    []
    [Ih2_rhs]
        type = ParsedODEKernel
        variable = Ih2
        coupled_variables = 'Two2 Tfh2'
        postprocessors = 'heater_on'
        expression = '-heater_on * ((Tset - Two2) / Ti + (max(0, min(qmax, Kp * ((Tset - Two2) + Ih2 - Td * (Two2 - Tfh2) / tauf))) - (Kp * ((Tset - Two2) + Ih2 - Td * (Two2 - Tfh2) / tauf))) / (Kp * Tt))'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Tfh2_dt]
        type = ADScalarTimeDerivative
        variable = Tfh2
    []
    [Tfh2_rhs]
        type = ParsedODEKernel
        variable = Tfh2
        coupled_variables = 'Two2'
        expression = '-(Two2 - Tfh2) / tauf'
        constant_names = 'tauf'
        constant_expressions = '${heater_tau_f}'
    []
    [outerwalltemp2]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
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
        use_fluid_node_temp = true
    []
    [innerwalltemp3_dt]
        type = ADScalarTimeDerivative
        variable = Twi3
    []
    [heater3]
        type = ParsedODEKernel
        variable = Two3
        coupled_variables = 'Ih3 Tfh3'
        expression = '-max(0, min(qmax, Kp * ((Tset - Two3) + Ih3 - Td * (Two3 - Tfh3) / tauf))) * Po / ((-4.454e-5 * Two3^2 - 0.4297 * Two3 + 8089.4) * (0.1816 * Two3 + 428.46) * Ao)'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Ih3_dt]
        type = ADScalarTimeDerivative
        variable = Ih3
    []
    [Ih3_rhs]
        type = ParsedODEKernel
        variable = Ih3
        coupled_variables = 'Two3 Tfh3'
        postprocessors = 'heater_on'
        expression = '-heater_on * ((Tset - Two3) / Ti + (max(0, min(qmax, Kp * ((Tset - Two3) + Ih3 - Td * (Two3 - Tfh3) / tauf))) - (Kp * ((Tset - Two3) + Ih3 - Td * (Two3 - Tfh3) / tauf))) / (Kp * Tt))'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Tfh3_dt]
        type = ADScalarTimeDerivative
        variable = Tfh3
    []
    [Tfh3_rhs]
        type = ParsedODEKernel
        variable = Tfh3
        coupled_variables = 'Two3'
        expression = '-(Two3 - Tfh3) / tauf'
        constant_names = 'tauf'
        constant_expressions = '${heater_tau_f}'
    []
    [outerwalltemp3]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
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
        use_fluid_node_temp = true
    []
    [innerwalltemp4_dt]
        type = ADScalarTimeDerivative
        variable = Twi4
    []
    [heater4]
        type = ParsedODEKernel
        variable = Two4
        coupled_variables = 'Ih4 Tfh4'
        expression = '-max(0, min(qmax, Kp * ((Tset - Two4) + Ih4 - Td * (Two4 - Tfh4) / tauf))) * Po / ((-4.454e-5 * Two4^2 - 0.4297 * Two4 + 8089.4) * (0.1816 * Two4 + 428.46) * Ao)'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Ih4_dt]
        type = ADScalarTimeDerivative
        variable = Ih4
    []
    [Ih4_rhs]
        type = ParsedODEKernel
        variable = Ih4
        coupled_variables = 'Two4 Tfh4'
        postprocessors = 'heater_on'
        expression = '-heater_on * ((Tset - Two4) / Ti + (max(0, min(qmax, Kp * ((Tset - Two4) + Ih4 - Td * (Two4 - Tfh4) / tauf))) - (Kp * ((Tset - Two4) + Ih4 - Td * (Two4 - Tfh4) / tauf))) / (Kp * Tt))'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Tfh4_dt]
        type = ADScalarTimeDerivative
        variable = Tfh4
    []
    [Tfh4_rhs]
        type = ParsedODEKernel
        variable = Tfh4
        coupled_variables = 'Two4'
        expression = '-(Two4 - Tfh4) / tauf'
        constant_names = 'tauf'
        constant_expressions = '${heater_tau_f}'
    []
    [outerwalltemp4]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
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
        use_fluid_node_temp = true
    []
    [innerwalltemp5_dt]
        type = ADScalarTimeDerivative
        variable = Twi5
    []
    [heater5]
        type = ParsedODEKernel
        variable = Two5
        coupled_variables = 'Ih5 Tfh5'
        expression = '-max(0, min(qmax, Kp * ((Tset - Two5) + Ih5 - Td * (Two5 - Tfh5) / tauf))) * Po / ((-4.454e-5 * Two5^2 - 0.4297 * Two5 + 8089.4) * (0.1816 * Two5 + 428.46) * Ao)'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Ih5_dt]
        type = ADScalarTimeDerivative
        variable = Ih5
    []
    [Ih5_rhs]
        type = ParsedODEKernel
        variable = Ih5
        coupled_variables = 'Two5 Tfh5'
        postprocessors = 'heater_on'
        expression = '-heater_on * ((Tset - Two5) / Ti + (max(0, min(qmax, Kp * ((Tset - Two5) + Ih5 - Td * (Two5 - Tfh5) / tauf))) - (Kp * ((Tset - Two5) + Ih5 - Td * (Two5 - Tfh5) / tauf))) / (Kp * Tt))'
        constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao'
        constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer}'
    []
    [Tfh5_dt]
        type = ADScalarTimeDerivative
        variable = Tfh5
    []
    [Tfh5_rhs]
        type = ParsedODEKernel
        variable = Tfh5
        coupled_variables = 'Two5'
        expression = '-(Two5 - Tfh5) / tauf'
        constant_names = 'tauf'
        constant_expressions = '${heater_tau_f}'
    []
    [outerwalltemp5]
        type = ADPipeOuterWallAmbientTemperatureScalarKernel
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
        use_fluid_node_temp = true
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
        htc_ambient = htc_6_fn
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
        use_fluid_node_temp = true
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
        htc_ambient = htc_7_fn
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
        use_fluid_node_temp = true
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
        outputs = none
    []
    [mdot2]
        type = ScalarVariable
        variable = m2
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp1]
        type = ScalarVariable
        variable = T1
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp2]
        type = ScalarVariable
        variable = T2
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp3]
        type = ScalarVariable
        variable = T3
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp4]
        type = ScalarVariable
        variable = T4
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp5]
        type = ScalarVariable
        variable = T5
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp6]
        type = ScalarVariable
        variable = T6
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp7]
        type = ScalarVariable
        variable = T7
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [temp8]
        type = ScalarVariable
        variable = T8
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [mintemp]
        type = ParsedPostprocessor
        expression = 'min(temp1,min(temp2,min(temp3,min(temp4,min(temp5,min(temp6,min(temp7,temp8)))))))'
        pp_names = 'temp1 temp2 temp3 temp4 temp5 temp6 temp7 temp8'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [maxtemp]
        type = ParsedPostprocessor
        expression = 'max(temp1,max(temp2,max(temp3,max(temp4,max(temp5,max(temp6,max(temp7,temp8)))))))'
        pp_names = 'temp1 temp2 temp3 temp4 temp5 temp6 temp7 temp8'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [avetemp]
        type = ParsedPostprocessor
        expression = '(maxtemp+mintemp)/2'
        pp_names = 'maxtemp mintemp'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    # FLiNaK density at the mean of the extreme leg temperatures, used by the drain-regime kernels
    [rho]
        type = ParsedPostprocessor
        expression = '-0.73*avetemp+2729'
        pp_names = 'avetemp'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    # Volumetric flow rate of branch A [L/min] (plotted)
    [flowrateLPM]
        type = ParsedPostprocessor
        expression = 'mdot1/rho*1000*60'
        pp_names = 'mdot1 rho'
        execute_on = 'INITIAL TIMESTEP_END'
    []
    [heater_on]
        type = FunctionValuePostprocessor
        function = heaters_on_fn
        execute_on = 'INITIAL TIMESTEP_BEGIN'
        outputs = none
    []
    [gas_open]
        type = FunctionValuePostprocessor
        function = drain_active_fn
        execute_on = 'INITIAL TIMESTEP_BEGIN'
        outputs = none
    []
    [mfc_excess_mdot]
        type = FunctionValuePostprocessor
        function = mfc_excess_fn
        execute_on = 'INITIAL TIMESTEP_BEGIN'
        outputs = none
    []
    # Salt lengths and fill fractions execute on LINEAR (before every residual evaluation,
    # including PJFNK's matrix-free products), so the hydrostatic head and the friction/inertia
    # blending are implicit in s. A head lagged by one step makes the branch A/B U-tube mode
    # unstable for omega*dt > 2 near the end of the drain.
    [len_a]
        type = ScalarVariable
        variable = s_a
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
    []
    [len_b]
        type = ScalarVariable
        variable = s_b
        execute_on = 'INITIAL LINEAR TIMESTEP_END'
        outputs = none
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
    # Free-surface elevations above the drain port [m] (plotted)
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
    # Salt handed over the top [kg/s]; the same expression as in salt_a_open and salt_b_open
    [mtop_pp]
        type = ParsedPostprocessor
        pp_names = 'len_a len_b mdot1'
        expression = 'mdot1 * (0.5 * (1 + mdot1 / sqrt(mdot1^2 + ${m_top_eps}^2)) * min(max((len_a - (${s_full_a} - ${top_blend})) / ${top_blend}, 0), 1) + 0.5 * (1 - mdot1 / sqrt(mdot1^2 + ${m_top_eps}^2)) * min(max((len_b - (${s_full_b} - ${top_blend})) / ${top_blend}, 0), 1))'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    # Net salt-length rates [m/s]; zero before the drain
    [len_rate_a]
        type = ParsedPostprocessor
        pp_names = 'gas_open mdot1 mtop_pp rho'
        expression = 'gas_open * (mdot1 - mtop_pp) / (rho * ${flow_area})'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [len_rate_b]
        type = ParsedPostprocessor
        pp_names = 'gas_open mdot2 mtop_pp rho'
        expression = 'gas_open * (mtop_pp - mdot2) / (rho * ${flow_area})'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    # Allowed salt-length change per step. Inside leg i, moving toward a leg boundary at
    # distance d with leg j beyond it: ds_max = dphi_max*L_i if d > dphi_max*L_i, else
    # d + dphi_max*L_j. Beyond the drain port the allowance is ds_overdrain.
    [ds_max_a]
        type = ParsedPostprocessor
        pp_names = 'len_a len_rate_a'
        expression = 'if(len_a >= ${slo1} & len_a < ${slo2}, if(len_rate_a < 0, if(len_a - ${slo1} > ${dphi_max} * ${length1}, ${dphi_max} * ${length1}, len_a - ${slo1} + ${ds_overdrain}), if(${slo2} - len_a > ${dphi_max} * ${length1}, ${dphi_max} * ${length1}, ${slo2} - len_a + ${dphi_max} * ${length2})), 0) + if(len_a >= ${slo2} & len_a < ${slo3}, if(len_rate_a < 0, if(len_a - ${slo2} > ${dphi_max} * ${length2}, ${dphi_max} * ${length2}, len_a - ${slo2} + ${dphi_max} * ${length1}), if(${slo3} - len_a > ${dphi_max} * ${length2}, ${dphi_max} * ${length2}, ${slo3} - len_a + ${dphi_max} * ${length3})), 0) + if(len_a >= ${slo3} & len_a < ${slo4}, if(len_rate_a < 0, if(len_a - ${slo3} > ${dphi_max} * ${length3}, ${dphi_max} * ${length3}, len_a - ${slo3} + ${dphi_max} * ${length2}), if(${slo4} - len_a > ${dphi_max} * ${length3}, ${dphi_max} * ${length3}, ${slo4} - len_a + ${dphi_max} * ${length4})), 0) + if(len_a >= ${slo4} & len_a < ${slo5}, if(len_rate_a < 0, if(len_a - ${slo4} > ${dphi_max} * ${length4}, ${dphi_max} * ${length4}, len_a - ${slo4} + ${dphi_max} * ${length3}), if(${slo5} - len_a > ${dphi_max} * ${length4}, ${dphi_max} * ${length4}, ${slo5} - len_a + ${dphi_max} * ${length5})), 0) + if(len_a >= ${slo5} & len_a <= ${s_full_a}, if(len_rate_a < 0, if(len_a - ${slo5} > ${dphi_max} * ${length5}, ${dphi_max} * ${length5}, len_a - ${slo5} + ${dphi_max} * ${length4}), ${dphi_max} * ${length5}), 0) + if(len_a < 0 | len_a > ${s_full_a}, ${ds_overdrain}, 0)'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [ds_max_b]
        type = ParsedPostprocessor
        pp_names = 'len_b len_rate_b'
        expression = 'if(len_b >= ${slo8} & len_b < ${slo7}, if(len_rate_b < 0, if(len_b - ${slo8} > ${dphi_max} * ${length8}, ${dphi_max} * ${length8}, len_b - ${slo8} + ${ds_overdrain}), if(${slo7} - len_b > ${dphi_max} * ${length8}, ${dphi_max} * ${length8}, ${slo7} - len_b + ${dphi_max} * ${length7})), 0) + if(len_b >= ${slo7} & len_b < ${slo6}, if(len_rate_b < 0, if(len_b - ${slo7} > ${dphi_max} * ${length7}, ${dphi_max} * ${length7}, len_b - ${slo7} + ${dphi_max} * ${length8}), if(${slo6} - len_b > ${dphi_max} * ${length7}, ${dphi_max} * ${length7}, ${slo6} - len_b + ${dphi_max} * ${length6})), 0) + if(len_b >= ${slo6} & len_b <= ${s_full_b}, if(len_rate_b < 0, if(len_b - ${slo6} > ${dphi_max} * ${length6}, ${dphi_max} * ${length6}, len_b - ${slo6} + ${dphi_max} * ${length7}), ${dphi_max} * ${length6}), 0) + if(len_b < 0 | len_b > ${s_full_b}, ${ds_overdrain}, 0)'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
    []
    [dt_level]
        type = ParsedPostprocessor
        pp_names = 'ds_max_a ds_max_b len_rate_a len_rate_b'
        expression = 'min(ds_max_a / max(abs(len_rate_a), 1e-9), ds_max_b / max(abs(len_rate_b), 1e-9))'
        execute_on = 'INITIAL TIMESTEP_END'
        outputs = none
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
    nl_abs_tol = 1e-6
    nl_max_its = 25
    start_time = 0
    end_time = 74000
    dtmax = ${dt_max}
    dtmin = 1e-7 # the end of the drain needs very small steps
    # The smallest dt of the three steppers is used.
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