# MSTTE FLiNaK loop: steady-state operation (two-leg-group closed loop model).
#
# Units: SI (m, s, kg, Pa, K, W). Temperatures in the output are in K.
#
# The loop starts from an estimated steady state with the pump running at a constant head and
# legs 1-5 held at steady_temperature by PID-controlled heaters. The transient is run until the
# flow rate and the temperatures stop changing. There is no pump trip, no heater trip and no
# gas in the loop; the salt fills all legs, so FLiNaK properties are used directly.
#
# Hydraulics
#   Closed loop: m1 = m2. Legs 1-5 give the flow m1 and the pressure drop dPc.
#   Legs 6-8 (with the pump in leg 8) balance dPc through the coupled-pressure momentum kernel.
#   Momentum kernels: v = m/(rho_ref A); reference_pressure_drop = P_out - P_in along the flow.
#
# Requires an application build providing ADIncompressibleMomentumSPScalarKernel,
# ADCoupledPressureIncompressibleMomentumSPScalarKernel, ADIncompressibleEnergySPScalarKernel and
# ADPipeInnerWallTemperatureScalarKernel with use_fluid_node_temp.
# Requires the data file furnace_ambient.csv (leg-8 furnace ambient temperature).
#
# Legs (closed-loop flow order 1 -> 8; the pump is in leg 8, z = 0 is the lowest point):
#   1  up, 5 deg incline, contains the HIS   PID heater
#   2  vertical up                           PID heater
#   3  vertical up, test section             PID heater (test_HTC to ambient)
#   4  vertical up                           PID heater
#   5  up, 5 deg incline, to the top         PID heater
#   6  vertical down                         no heater, room ambient
#   7  down, 5 deg incline                   no heater, room ambient
#   8  down to the pump, pump                no heater, furnace ambient (furnace_ambient.csv)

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
length1 = '${fparse (2.54/100*(8.82+15.24))}'
length2 = 0.427
length3 = 0.359
length4 = 0.103
length5 = 0.356
length6 = 0.797
length7 = 0.076
length8 = '${fparse 0.450+0.315+0.465+0.400}'
height_change1 = '${fparse length1*sin(5/180*pi)}'
height_change2 = ${length2}
height_change3 = ${length3}
height_change4 = ${length4}
height_change5 = '${fparse length5*sin(5/180*pi)}'
height_change6 = -${length6}
height_change7 = '${fparse -length7*sin(5/180*pi)}'
# Leg 8 closes the loop exactly (measured -0.1697 m). The 3.3e-5 m rounding error
# would otherwise leave a net loop head that drives a spurious flow.
height_change8 = '${fparse -(height_change1 + height_change2 + height_change3 + height_change4 + height_change5 + height_change6 + height_change7)}'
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
roughness = 0.000015 # [m]
plenum_pressure = '${fparse (1.0+14.7)*6894.8}' # [Pa] reference pressure
steady_pump_gain = 153349.2 # [Pa] pump pressure rise
HIS_loss = 1.0
forms_loss1 = '${fparse 1.25 + 1.25 + HIS_loss + 2.0}' # two elbows + HIS + two ports
forms_loss2 = 1.25 # elbow
forms_loss3 = 0.0 # straight test section
forms_loss4 = 1.25 # elbow
forms_loss5 = 2.0 # two ports
forms_loss6 = 1.25 # elbow
forms_loss7 = 1.25 # elbow
forms_loss8 = 3.0 # two ~90 deg elbows + one ~45 deg elbow

# ---- thermal ----
steady_temperature = '${fparse 550.0+273.15}' # [K] initial salt/wall temperature; heater setpoint
room_temperature = 293.15 # [K] ambient for legs 1-7
# Outer wall to ambient for all legs except leg 3 [W/m2-K]. Tuned: the measured wall temperatures of
# legs 6 and 7 are about 550 C, so these legs lose little heat. Any value from 0.05 to 0.75 gives
# the same RMSPE against the thermocouples (the data cannot discriminate within that range).
# From about 1.0 the heaters saturate at heater_qmax and the loop does not reach steady state.
ambient_HTC = 0.5
test_HTC = 6.0 # [W/m2-K] outer wall to ambient, test section (leg 3)

# ---- heaters on legs 1-5: PID controller with a power limit ----
# Outer-wall heat flux [W/m2] = clip(u, 0, heater_qmax) (heaters cannot cool), with
#   e = T_set - Two,   u = Kp (e + I - Td (Two - Tf)/tau_f)
#   dI/dt = e/Ti + (clip(u) - u)/(Kp Tt)   (integral with back-calculation anti-windup)
#   tau_f dTf/dt = Two - Tf                (filtered measurement; derivative acts on the measurement)
# The controller measures the local outer-wall temperature. The heaters stay on for the whole run.
# heater_qmax is the fitted parameter. At the tuned ambient_HTC, the heaters on legs 1, 2, 4 and 5
# need about 870 W/m2 to hold the setpoint. The heater on leg 3 needs about 1380 W/m2 and
# saturates at heater_qmax. The other gains have little effect on the results.
heater_setpoint = ${steady_temperature} # [K]
heater_Kp = 1000.0 # [W/m2-K] proportional gain
heater_Ti = 300.0 # [s] integral time
heater_Td = 5.0 # [s] derivative time
heater_tau_f = 1.0 # [s] derivative filter time constant
heater_Tt = 50.0 # [s] anti-windup tracking time
heater_qmax = 1250.0 # [W/m2] maximum heater flux
heater_q0 = 870.0 # [W/m2] heater flux at t = 0 (about the steady value); sets the initial integral state I = q0/Kp

# ---- property correlations used in the kernel expressions ----
# FLiNaK density rho = c0 - c1 T [kg/m3] (same as FlinakFluidProperties), T in K
rho_flinak_c0 = 2729.0
rho_flinak_c1 = 0.73
# SS316 density [kg/m3] = a2 T^2 + a1 T + a0 and heat capacity [J/kg-K] = b1 T + b0 (same as
# ThermalSS316Properties), T in K
rho_ss316_a2 = -4.454e-5
rho_ss316_a1 = -0.4297
rho_ss316_a0 = 8089.4
cp_ss316_b1 = 0.1816
cp_ss316_b0 = 428.46

# ---- time stepping ----
# dt(t) = min(dt_max, dt_min + dt_slope * t): small steps at the start, then large steps.
dt_min = 0.1 # [s]
dt_max = 300.0 # [s]
dt_slope = 0.2 # [-]
end_time = 7200.0 # [s] the experimental steady-state period ends at 7200 s

[FluidProperties]
  [FLiNaK]
    type = FlinakFluidProperties
  []
[]

[SolidProperties]
  [SS316]
    type = ThermalSS316Properties
  []
[]

[Functions]
  [dt_fn]
    type = ParsedFunction
    expression = 'min(dtmax, dtmin + slope * t)'
    symbol_names = 'dtmin dtmax slope'
    symbol_values = '${dt_min} ${dt_max} ${dt_slope}'
  []
  [leg8_ambientT]
    type = PiecewiseLinear
    data_file = 'furnace_ambient.csv'
    format = columns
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
  [dPc]
    family = SCALAR
    initial_condition = 0.0
  []
  [Ih1]
    family = SCALAR
    initial_condition = '${fparse heater_q0/heater_Kp}'
  []
  [Tfh1]
    family = SCALAR
    initial_condition = ${steady_temperature}
  []
  [Ih2]
    family = SCALAR
    initial_condition = '${fparse heater_q0/heater_Kp}'
  []
  [Tfh2]
    family = SCALAR
    initial_condition = ${steady_temperature}
  []
  [Ih3]
    family = SCALAR
    initial_condition = '${fparse heater_q0/heater_Kp}'
  []
  [Tfh3]
    family = SCALAR
    initial_condition = ${steady_temperature}
  []
  [Ih4]
    family = SCALAR
    initial_condition = '${fparse heater_q0/heater_Kp}'
  []
  [Tfh4]
    family = SCALAR
    initial_condition = ${steady_temperature}
  []
  [Ih5]
    family = SCALAR
    initial_condition = '${fparse heater_q0/heater_Kp}'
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
  # ---------------- momentum: legs 1-5 ----------------
  [legs1_5_mom]
    type = ADIncompressibleMomentumSPScalarKernel
    variable = 'm1'
    reference_pressure_drop = 'dPc'
    temperatures = 'T1 T2 T3 T4 T5'
    fp = 'FLiNaK FLiNaK FLiNaK FLiNaK FLiNaK'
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
  [legs1_5_mom_dt]
    type = ADScalarTimeDerivative
    variable = 'm1'
  []

  # ---------------- closed-loop momentum ----------------
  # Legs 6-8 momentum is solved for dPc; m2 = m1.
  [legs6_8_mom]
    type = ADCoupledPressureIncompressibleMomentumSPScalarKernel
    variable = 'dPc'
    coupled_mass_flow_rate = 'm2'
    temperatures = 'T6 T7 T8'
    fp = 'FLiNaK FLiNaK FLiNaK'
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
  [legs6_8_dt]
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
  # ---------------- energy ----------------
  # Per leg: fluid T, inner wall Twi, outer wall Two (see the leg table in the header).
  # Legs 1-5: PID heater (heaterN kernel, always on) plus
  # loss to ambient through the outer-wall kernel.
  [temp1]
    type = ADIncompressibleEnergySPScalarKernel
    mass_flow_rate = 'm1'
    inlet_temperature = 'T8'
    outlet_temperature = 'T2'
    wall_temperature = 'Twi1'
    area = ${flow_area}
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length1}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h1'
    variable = T1
    use_fluid_node_temp = true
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
    expression = '-max(0, min(qmax, Kp * ((Tset - Two1) + Ih1 - Td * (Two1 - Tfh1) / tauf))) * Po / ((rs2 * Two1^2 + rs1 * Two1 + rs0) * (cs1 * Two1 + cs0) * Ao)'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
  []
  [Ih1_dt]
    type = ADScalarTimeDerivative
    variable = Ih1
  []
  [Ih1_rhs]
    type = ParsedODEKernel
    variable = Ih1
    coupled_variables = 'Two1 Tfh1'
    expression = '-((Tset - Two1) / Ti + (max(0, min(qmax, Kp * ((Tset - Two1) + Ih1 - Td * (Two1 - Tfh1) / tauf))) - (Kp * ((Tset - Two1) + Ih1 - Td * (Two1 - Tfh1) / tauf))) / (Kp * Tt))'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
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
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length2}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h2'
    variable = T2
    use_fluid_node_temp = true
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
    expression = '-max(0, min(qmax, Kp * ((Tset - Two2) + Ih2 - Td * (Two2 - Tfh2) / tauf))) * Po / ((rs2 * Two2^2 + rs1 * Two2 + rs0) * (cs1 * Two2 + cs0) * Ao)'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
  []
  [Ih2_dt]
    type = ADScalarTimeDerivative
    variable = Ih2
  []
  [Ih2_rhs]
    type = ParsedODEKernel
    variable = Ih2
    coupled_variables = 'Two2 Tfh2'
    expression = '-((Tset - Two2) / Ti + (max(0, min(qmax, Kp * ((Tset - Two2) + Ih2 - Td * (Two2 - Tfh2) / tauf))) - (Kp * ((Tset - Two2) + Ih2 - Td * (Two2 - Tfh2) / tauf))) / (Kp * Tt))'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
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
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length3}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h3'
    variable = T3
    use_fluid_node_temp = true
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
    expression = '-max(0, min(qmax, Kp * ((Tset - Two3) + Ih3 - Td * (Two3 - Tfh3) / tauf))) * Po / ((rs2 * Two3^2 + rs1 * Two3 + rs0) * (cs1 * Two3 + cs0) * Ao)'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
  []
  [Ih3_dt]
    type = ADScalarTimeDerivative
    variable = Ih3
  []
  [Ih3_rhs]
    type = ParsedODEKernel
    variable = Ih3
    coupled_variables = 'Two3 Tfh3'
    expression = '-((Tset - Two3) / Ti + (max(0, min(qmax, Kp * ((Tset - Two3) + Ih3 - Td * (Two3 - Tfh3) / tauf))) - (Kp * ((Tset - Two3) + Ih3 - Td * (Two3 - Tfh3) / tauf))) / (Kp * Tt))'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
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
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length4}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h4'
    variable = T4
    use_fluid_node_temp = true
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
    expression = '-max(0, min(qmax, Kp * ((Tset - Two4) + Ih4 - Td * (Two4 - Tfh4) / tauf))) * Po / ((rs2 * Two4^2 + rs1 * Two4 + rs0) * (cs1 * Two4 + cs0) * Ao)'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
  []
  [Ih4_dt]
    type = ADScalarTimeDerivative
    variable = Ih4
  []
  [Ih4_rhs]
    type = ParsedODEKernel
    variable = Ih4
    coupled_variables = 'Two4 Tfh4'
    expression = '-((Tset - Two4) / Ti + (max(0, min(qmax, Kp * ((Tset - Two4) + Ih4 - Td * (Two4 - Tfh4) / tauf))) - (Kp * ((Tset - Two4) + Ih4 - Td * (Two4 - Tfh4) / tauf))) / (Kp * Tt))'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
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
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length5}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h5'
    variable = T5
    use_fluid_node_temp = true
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
    expression = '-max(0, min(qmax, Kp * ((Tset - Two5) + Ih5 - Td * (Two5 - Tfh5) / tauf))) * Po / ((rs2 * Two5^2 + rs1 * Two5 + rs0) * (cs1 * Two5 + cs0) * Ao)'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
  []
  [Ih5_dt]
    type = ADScalarTimeDerivative
    variable = Ih5
  []
  [Ih5_rhs]
    type = ParsedODEKernel
    variable = Ih5
    coupled_variables = 'Two5 Tfh5'
    expression = '-((Tset - Two5) / Ti + (max(0, min(qmax, Kp * ((Tset - Two5) + Ih5 - Td * (Two5 - Tfh5) / tauf))) - (Kp * ((Tset - Two5) + Ih5 - Td * (Two5 - Tfh5) / tauf))) / (Kp * Tt))'
    constant_names = 'qmax Kp Ti Td tauf Tt Tset Po Ao rs2 rs1 rs0 cs1 cs0'
    constant_expressions = '${heater_qmax} ${heater_Kp} ${heater_Ti} ${heater_Td} ${heater_tau_f} ${heater_Tt} ${heater_setpoint} ${wall_outer_perimeter} ${wall_area_outer} ${rho_ss316_a2} ${rho_ss316_a1} ${rho_ss316_a0} ${cp_ss316_b1} ${cp_ss316_b0}'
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
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length6}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h6'
    variable = T6
    use_fluid_node_temp = true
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
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length7}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h7'
    variable = T7
    use_fluid_node_temp = true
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
    fp = FLiNaK
    reference_fp = FLiNaK
    length = ${length8}
    perimeter = '${flow_perimeter}'
    reference_pressure = ${plenum_pressure}
    heat_transfer_coefficient = 'h8'
    variable = T8
    use_fluid_node_temp = true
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
    fluid_properties = FLiNaK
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
    fluid_properties = FLiNaK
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
    fluid_properties = FLiNaK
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
    fluid_properties = FLiNaK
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
    fluid_properties = FLiNaK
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
    fluid_properties = FLiNaK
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
    fluid_properties = FLiNaK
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
    fluid_properties = FLiNaK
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

  [rho]
    type = ParsedPostprocessor
    expression = '-${rho_flinak_c1}*avetemp+${rho_flinak_c0}'
    pp_names = 'avetemp'
    execute_on = 'INITIAL TIMESTEP_END'
    outputs = none
  []
  # Volumetric flow rate of legs 1-5 [L/min] (plotted)
  [flowrateLPM]
    type = ParsedPostprocessor
    expression = 'mdot1/rho*1000*60'
    pp_names = 'mdot1 rho'
    execute_on = 'INITIAL TIMESTEP_END'
  []
  # ---- steady-state indicators: absolute change over the last time step (mass flow rate [kg/s], average temperature [K]) ----
  [mdot1_change]
    type = ChangeOverTimePostprocessor
    postprocessor = mdot1
    change_with_respect_to_initial = false
    take_absolute_value = true
    execute_on = 'TIMESTEP_END'
  []
  [avetemp_change]
    type = ChangeOverTimePostprocessor
    postprocessor = avetemp
    change_with_respect_to_initial = false
    take_absolute_value = true
    execute_on = 'TIMESTEP_END'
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
  # PJFNK is required: the AD Jacobian lacks some momentum coupling terms; the
  # matrix-free products recover them.
  solve_type = 'PJFNK'
  petsc_options_iname = '-pc_type -pc_factor_shift_type'
  petsc_options_value = ' lu       NONZERO'
  automatic_scaling = true
  compute_scaling_once = false
  nl_rel_tol = 1e-10
  nl_abs_tol = 1e-6
  nl_max_its = 25
  start_time = 0
  end_time = ${end_time}
  dtmax = ${dt_max}
  [TimeStepper]
    type = FunctionDT
    function = dt_fn
    min_dt = '${fparse dt_min/100}'
  []
[]

[Outputs]
  [out]
    type = CSV
    execute_on = 'TIMESTEP_END'
  []
[]
