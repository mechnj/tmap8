# Molten Salt Tritium Transport Experiment: Pump Coastdown and Gravity Drain

This example uses MOOSE's Thermal Hydraulics Module (THM) [Path-Integrated Incompressible Flow Model](modules/thermal_hydraulics/theory_manual/path_integrated_incompressible_model/index.md) to simulate a pump coastdown and gravity drain of the FLiNaK salt loop in the Molten Salt Tritium Transport Experiment (MSTTE) at Idaho National Laboratory (INL) [!citep](fuerst2025mstte). MSTTE is a forced-convection fluoride salt loop built to measure hydrogen isotope permeation through structural materials in flowing salt. It provides semi-integral validation data for tritium transport codes used in molten salt reactor and fusion blanket analysis [!citep](fuerst2025mstte).

The simulated transient has three stages:

1. The loop starts at steady state with the pump running and the external test-section walls held at 550 $^\circ$C by PID-controlled heaters.
2. At $t = 7200$ s the pump trips and its head coasts down. At the same time the salt starts to drain by gravity through the stopped pump into the open salt tank, and argon cover gas replaces it. There is no drain valve.
3. At $t = 13000$ s the heaters are switched off, and the empty pipework cools toward ambient.

The drain is the challenging part of this case. Once gas enters at the top of the loop, the loop no longer forms a closed hydraulic circuit. The model therefore switches from the closed-loop equations to a *two-branch* formulation, in which each side of the loop drains independently through a shared junction (see [#drain]). Without this treatment, a closed-loop model predicts a spurious thermosiphon through the furnace leg after the drain.

A single input file is provided: [!file](MSTTE_model_open_drain.i). It reads the furnace ambient temperature history from `furnace_ambient.csv`.

## Experimental Loop Description

!style halign=left
MSTTE is built by mating a Copenhagen Atomics pumped salt loop with an external test section [!citep](fuerst2025mstte):

- **Copenhagen Atomics loop.** Holds the salt tank, pump, flow meter and pressure gauge inside a furnace rated to 700 $^\circ$C, within an inert argon enclosure. The tank holds 56 kg of FLiNaK (LiF-NaF-KF, 46.5-11.5-42 mol%), and the pump delivers 50 to 300 L/min.
- **External test section.** Contains the hydrogen injection system (HIS), the permeation test section, and a plenum at the top of the loop. The plenum provides a free surface and an argon cover gas.

The test-section tubing is SS316 with an outer diameter of 38.1 mm and a wall thickness of 3.05 mm. All salt-contacting components are heated with mineral-insulated heat tape inside 76.2 mm insulating jackets. All horizontally oriented components are tilted by 5$^\circ$ so that the salt drains passively back to the tank [!citep](fuerst2025mstte).

The salt leaves the pump through the lower port and enters the HIS, which consists of three closed-end SS316 tubes inserted into the flow path. It then rises through the permeation test section, a vertical 902 mm tube with a 356 mm vacuum chamber around its central portion. From there it passes along the top leg to the plenum and descends back to the tank return port [!citep](fuerst2025mstte).

## Model Description

!style halign=left
The loop is represented by eight flow legs, each with one fluid node and two wall nodes. The leg lengths and elevation changes follow the as-built loop. Legs 1-5 form the external test section, from the pump exit up through the test section to the top of the loop. Legs 6-8 return the salt to the furnace, where leg 8 lumps together the furnace-side piping and the pump. The drain port sits at the lowest point of the loop ($z = 0$), between legs 8 and 1.

!table id=tab:legs caption=Flow legs of the MSTTE model, listed in closed-loop flow order.
| Leg | Length [m] | Orientation | Contents | Outer-wall boundary condition |
| :-- | :-- | :-- | :-- | :-- |
| 1 | 0.611 | up, 5$^\circ$ incline | HIS, two elbows, two ports | PID heater, loss to room ambient |
| 2 | 0.427 | vertical up | permeation test section below the vacuum chamber | PID heater, loss to room ambient |
| 3 | 0.359 | vertical up | permeation test section inside the vacuum chamber | PID heater, loss to room ambient (`test_HTC`) |
| 4 | 0.103 | vertical up | permeation test section above the vacuum chamber | PID heater, loss to room ambient |
| 5 | 0.356 | up, 5$^\circ$ incline | top leg to the highest point, $z_{top} = 0.973$ m | PID heater, loss to room ambient |
| 6 | 0.797 | vertical down | return line | no heater, room ambient |
| 7 | 0.076 | down, 5$^\circ$ incline | return line | no heater, room ambient |
| 8 | 1.630 | down to the drain port | furnace piping and pump | no heater, furnace ambient (`furnace_ambient.csv`) |

The elevation change of leg 8 is computed as whatever closes the loop exactly, rather than taken from the measured value of $-0.1697$ m. The two differ by only $3.3 \times 10^{-5}$ m. Even so, the mismatch would leave a small net head around the loop and, after the drain, drive a spurious flow of argon between the two branches.

[tab:loop_params] lists the main input parameters. All areas, perimeters and lengths are computed once at the top of the input file and passed to every kernel:

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i start=# ---- geometry [m] ---- end=height_change1 = link=false

!table id=tab:loop_params caption=Main parameters of the MSTTE model.
| Parameter | Value | Units |
| :-- | :-- | :-- |
| Pipe outer diameter | 0.0381 | m |
| Pipe wall thickness | 0.00305 | m |
| Incline of near-horizontal legs | 5 | deg |
| Pipe roughness | 1.5 $\times 10^{-5}$ | m |
| Cover-gas (reference) pressure | 1.082 $\times 10^{5}$ | Pa |
| Steady-state salt and heated-wall temperature | 823.15 | K |
| Steady pump pressure rise | 153349.2 | Pa |
| Pump trip time and drain start time | 7200 | s |
| Pump head coastdown time constant, $\tau_{pump}$ (placeholder) | 5 | s |
| Heater trip time | 13000 | s |
| Outer-wall heat transfer coefficient to ambient, $h_{amb}$ | 1.5 | W/(m$^2$ K) |
| Outer-wall heat transfer coefficient to ambient, leg 3 | 6.0 | W/(m$^2$ K) |
| Effective loss coefficient of leg 6 before the heater trip (fitted) | 0.05 | W/(m$^2$ K) |
| Effective loss coefficient of leg 7 before the heater trip (fitted) | 0.35 | W/(m$^2$ K) |
| Room temperature | 293.15 | K |
| Heater maximum flux, $q_{max}$ (fitted) | 1250 | W/m$^2$ |
| Heater proportional gain, $K_p$ | 1000 | W/(m$^2$ K) |
| Heater integral time, $T_i$ | 300 | s |
| Heater derivative time, $T_d$ | 5 | s |
| Drain-path loss coefficient, $K_d$ (placeholder) | $10^{4}$ | n/a |
| Plenum volume | 178.46 | in$^3$ |
| Plenum vent conductance, $C_{vent}$ (placeholder) | $10^{-7}$ | kg/(s Pa) |

The legs 7-8 and 8-1 wall-conduction spacings (`harmonic_length78`, `harmonic_length81`) include an extra 2.0 m (`insul_extra`), which represents the insulation between the furnace and legs 7 and 1.

The values marked *fitted* were adjusted against the measured wall temperatures. The values marked *placeholder* are not constrained by the available data: the pump rundown time, the drain-path loss coefficient and the plenum vent conductance are not known. The drain time reported by the model (about 300 s) therefore depends on $K_d$ and has not been validated.

## Nomenclature

!style halign=left
[tab:variables] lists the scalar variables used in this example. The temperature variables are repeated once per leg ($i = 1, \ldots, 8$).

!table id=tab:variables caption=Nomenclature of scalar variables.
| Variable | Description | Units |
| :-- | :-- | :-- |
| `m1` | Mass flow rate in legs 1-5 (branch A); positive from the drain port toward the top | kg/s |
| `m2` | Mass flow rate in legs 6-8 (branch B); positive from the top toward the drain port | kg/s |
| `m3` | Drain flow rate, $\dot m_3 = \dot m_2 - \dot m_1$; positive out of the loop | kg/s |
| `dPc` | Pressure change across legs 6-8 in the closed loop (closes the circuit), and across branch A while draining | Pa |
| `dPB` | Pressure change across branch B (drain regime only) | Pa |
| `Pj` | Junction gauge pressure at the drain port, relative to the tank gas (drain regime only) | Pa |
| `s_a`, `s_b` | Salt column length of branch A and branch B, measured along the pipe from the drain port | m |
| `G` | Cover-gas inventory, $(P_{gas} + P_{top}) V_{gas}$ (drain regime only) | Pa m$^3$ |
| `Ptop` | Plenum gauge pressure relative to the tank gas | Pa |
| `Ih1`-`Ih5` | Integral state of the heater controller on leg $i$ | K |
| `Tfh1`-`Tfh5` | Filtered outer-wall temperature used by the derivative term of the heater controller on leg $i$ | K |
| `T1`-`T8` | Fluid temperature of leg $i$, $T_i$ | K |
| `Twi1`-`Twi8` | Inner-surface wall temperature of leg $i$ | K |
| `Two1`-`Two8` | Outer-surface wall temperature of leg $i$ | K |

## Fluid and Solid Properties

!style halign=left
FLiNaK properties come from [FlinakFluidProperties](FlinakFluidProperties.md). Argon properties come from a [TemperaturePressureFunctionFluidProperties](TemperaturePressureFunctionFluidProperties.md) object built from [ParsedFunction](ParsedFunction.md) objects, with temperature as $x$ and pressure as $y$:

- **Viscosity:** Sutherland's law.
- **Conductivity:** the monatomic kinetic-theory relation $k = \tfrac{15}{4} R \mu$.
- **Heat capacity:** $c_p = \tfrac{5}{2} R$.
- **Density:** ideal gas evaluated at a fixed temperature (`T_argon_ref`). Argon buoyancy is neglected on purpose. An empty branch has a very small effective inertance, so pressure differences of order 1 Pa between temperature-dependent gas columns would otherwise drive unphysically large flows through the junction.

Each leg has its own fluid-property object (`fp1`-`fp8`), of type `BlendedFluidProperties`, which mixes FLiNaK and argon according to the leg's liquid fraction $\phi_i$ (see [#drain]):

- density and thermal conductivity are blended linearly in $\phi_i$;
- viscosity is blended log-linearly;
- specific heat is mass-weighted, so the product $\rho c_p$ of a partly filled leg is exact.

Before the drain, $\phi_i = 1$ and every object returns pure FLiNaK properties.

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=FluidProperties link=false

The pipe wall is SS316, represented by [ThermalSS316Properties](ThermalSS316Properties.md):

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=SolidProperties link=false

## Governing Equations and Scalar Kernels

!style halign=left
This example solves the discretized Path-Integrated Incompressible Flow Model equations derived in the [theory manual](modules/thermal_hydraulics/theory_manual/path_integrated_incompressible_model/index.md). The momentum kernels use a salt-equivalent velocity $v = \dot m/(\rho_{ref} A)$, with FLiNaK as the reference fluid. Hydrostatic head and friction losses use the blended density $\rho_i$ of each leg. Inertia is weighted by $\rho_i/\rho_{ref}$, so a gas-filled leg contributes almost no inertia. The `fp` parameter of both momentum kernels takes one fluid-property object per leg.

### Closed-loop regime (before the drain)

1. **Loop momentum balance.** Legs 1-5 use [ADIncompressibleMomentumSPScalarKernel](IncompressibleMomentumSPScalarKernel.md) to solve for `m1`. Legs 6-8 use [ADCoupledPressureIncompressibleMomentumSPScalarKernel](CoupledPressureIncompressibleMomentumSPScalarKernel.md) to solve for `dPc`, which closes the circuit. A [ParsedODEKernel](ParsedODEKernel.md) enforces `m2 = m1`, and another holds `m3 = 0`. The pump acts on leg 8 through a pump-head function (`pump_head_fn`) that holds the steady pressure rise until the pump trips and then decays as $\Delta P_{pump}(t) = \Delta P_0 / (1 + (t - t_{trip})/\tau_{pump})^2$. The rundown time $\tau_{pump}$ (`pump_tau`) is not known and is a placeholder for sensitivity studies:

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/branchA_mom link=false

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/CA_leg_pump link=false

   The legs 1-5 kernel (`branchA_mom`) stays active for the whole run. In the drain regime it serves as the branch-A momentum equation, with `dPc` set by the junction pressure.

2. **Leg energy balance.** [ADIncompressibleEnergySPScalarKernel](IncompressibleEnergySPScalarKernel.md) governs each fluid temperature. Inputs are the upstream and downstream temperatures, the leg's mass flow rate (`m1` for legs 1-5, `m2` for legs 6-8), and convective exchange with the inner wall. The heat transfer coefficient comes from a Dittus-Boelter correlation (`ADDittusBoelterHTCFunctorMaterial`) evaluated with the leg's blended properties. The energy kernels set `heat_transfer_bulk_temperature = node` and the inner-wall kernels set `use_fluid_node_temp = true`, so the fluid-wall exchange uses the node temperature $T_i$ rather than an average of the inlet and outlet temperatures. This keeps the fluid temperature bounded by the wall temperatures once the flow stops after the drain:

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/temp1 link=false

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=FunctorMaterials/h1 link=false

3. **Inner wall conjugate heat transfer.** [ADPipeInnerWallTemperatureScalarKernel](PipeInnerWallTemperatureScalarKernel.md) solves for each leg's inner wall temperature from three contributions: radial conduction to the outer wall node, axial conduction to the neighbouring inner wall nodes, and convection with the fluid:

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/innerwalltemp1 link=false

4. **Outer wall boundary condition.** Every outer-wall node has a time-derivative kernel, axial and radial conduction, and loss to ambient through [ADPipeOuterWallAmbientTemperatureScalarKernel](PipeOuterWallAmbientTemperatureScalarKernel.md). That kernel uses the coefficient `ambient_HTC` (the higher `test_HTC` on leg 3):
   - **Legs 1-5:** a PID-controlled heater adds a source term to the outer-wall equation (see below). The `heaters_switch` control disables it at the heater trip.
   - **Legs 6 and 7:** these legs have no heater. Until the heater trip they use a reduced effective loss coefficient (`ambient_HTC_6_hot`, `ambient_HTC_7_hot`), chosen by a time-dependent function so that the model matches the measured wall temperatures. This is an empirical fit, not a physical heat transfer coefficient. It absorbs heat paths that the model does not represent, such as the insulation and exchange with the furnace. After the heater trip they use `ambient_HTC`.
   - **Leg 8:** exchanges heat with the measured furnace ambient temperature `leg8_ambientT`, a [PiecewiseLinear](PiecewiseLinear.md) function read from `furnace_ambient.csv`.

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/outerwalltemp1 link=false

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/outerwalltemp8 link=false

5. **Heater controller.** Each heater on legs 1-5 is a PID controller with a power limit. It measures the local outer-wall temperature $T_{wo}$ and applies a heat flux to the outer wall surface:

   $$
   q = \min\left(q_{max}, \max(0, u)\right), \qquad u = K_p\left[e + I - T_d\,\frac{T_{wo} - T_f}{\tau_f}\right], \qquad e = T_{set} - T_{wo}
   $$

   where $I$ is the integral state and $T_f$ is a first-order filtered measurement of $T_{wo}$, so that the derivative term acts on the measurement and gives no kick when the setpoint changes. The two states are scalar variables with their own kernels:

   $$
   \frac{d I}{d t} = \frac{e}{T_i} + \frac{q - u}{K_p T_t}, \qquad \tau_f \frac{d T_f}{d t} = T_{wo} - T_f
   $$

   The second term in $dI/dt$ is back-calculation anti-windup with tracking time $T_t$. The heaters cannot cool, so $q \ge 0$. The integral is frozen after the heater trip. The source term enters the outer-wall equation as $-q P_o / (\rho c_p A_o)$ in K/s, with the SS316 density and heat capacity correlations. The heater is implicit in the wall temperature, so a [ParsedODEKernel](ParsedODEKernel.md) is sufficient and no new C++ is needed. The integral state starts at the value that gives the steady heater flux `heater_q0`, so there is no startup transient.

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/heater1 link=false

   !listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/Ih1_rhs link=false

   The maximum flux $q_{max}$ is the fitted parameter. It must exceed the flux that holds the setpoint before the trip (about 1100 W/m$^2$ in the model), otherwise the heater cannot hold 550 $^\circ$C. The other gains have little effect on the results once the heater has enough power.

### Two-branch drain regime id=drain

!style halign=left
At the pump trip, argon enters at the top of the loop ($z_{top}$), and the loop splits into two hydraulically separate branches that share the junction pressure $P_j$ at the drain port and exchange salt over the top:

- **branch A:** legs 1-5, flow $\dot m_1$, which is negative while draining;
- **branch B:** legs 8, 7, 6, measured upward from the drain port, with flow $\dot m_2$.

**Salt inventory.** The salt held in each branch is tracked as a salt column length $s$ (salt volume divided by flow area), measured along the branch from the drain port. Because the equations are linear in $s$, backward Euler has exactly one solution even where the pipe slope changes between legs. While the pump coasts down, salt still circulates over the top of the loop, so the branches exchange a flow $\dot m_{top}$:

$$
\frac{d s_a}{d t} = -\frac{\dot m_1 - \dot m_{top}}{\rho A}, \qquad \frac{d s_b}{d t} = \frac{\dot m_2 - \dot m_{top}}{\rho A}
$$

The total changes only by the drain flow, $d(s_a + s_b)/dt = -\dot m_3/(\rho A)$. The flow over the top is handed from a donor branch that is full at the top to the other branch:

$$
\dot m_{top} = \dot m_1\left[\tfrac12\left(1 + \tfrac{\dot m_1}{\sqrt{\dot m_1^2 + \epsilon^2}}\right) w_a + \tfrac12\left(1 - \tfrac{\dot m_1}{\sqrt{\dot m_1^2 + \epsilon^2}}\right) w_b\right]
$$

where $w_a$ and $w_b$ ramp from 0 to 1 over the last `top_blend` = 2 mm of each branch's salt length. Without this term, the circulation driven by the coasting pump would overfill branch A past the top of the loop and empty branch B. The same expression is evaluated in the `salt_a_open`, `salt_b_open` and `mtop_pp` objects, so it must be changed in all three together.

**Liquid fractions.** The liquid fraction of leg $i$, which starts at position $s_{lo,i}$ along its branch, is

$$
\phi_i = \min\left(1, \max\left(0, \frac{s - s_{lo,i}}{L_i}\right)\right)
$$

These fractions drive the `BlendedFluidProperties` objects, and through them the head, friction, inertia, heat capacity and heat transfer of each partly filled leg. The salt lengths (`len_a`, `len_b`) and the fractions (`phi1_pp`-`phi8_pp`) are postprocessors executed on `LINEAR`, that is, before every residual evaluation. The hydrostatic head is therefore implicit in $s$. A head lagged by one time step makes the U-tube oscillation between the two branches unstable once $\omega\,\Delta t > 2$, which happens near the end of the drain:

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=Postprocessors/phi1_pp link=false

**Branch momentum.** Branch A reuses `branchA_mom`. Branch B uses a second [ADIncompressibleMomentumSPScalarKernel](IncompressibleMomentumSPScalarKernel.md) on legs 6-8, which uses the same pump-head function, so the pump coastdown continues while the loop drains. Their pressure changes, written as outlet minus inlet along the flow direction, are prescribed from the junction pressure and the plenum pressure $P_{top}$ as $\Delta P_A = P_{top} - P_j$ (`dPc`) and $\Delta P_B = P_j - P_{top}$ (`dPB`). Mass conservation at the junction gives $\dot m_3 = \dot m_2 - \dot m_1$.

**Drain path.** There is no valve. The salt drains through the stopped pump into an open tank, and the pump passes flow in either direction. The junction pressure follows from a quadratic loss law:

$$
P_j - P_{drain} = \frac{K_d}{2 \rho A_d^2}\,\dot m_3 \sqrt{\dot m_3^2 + \epsilon^2}
$$

The terms are:

- $K_d$: the loss coefficient of the drain path, referred to the area $A_d$ (set to the pipe flow area). Its value is not known. The experiment gives no drain time, so $K_d$ is set to $10^{4}$, which gives a drain of about 300 s. Smaller values drain faster, roughly in proportion to $\sqrt{K_d}$;
- $\epsilon$: smooths the expression near $\dot m_3 = 0$;
- $P_{drain}$: the gauge pressure at the drain exit. The drain discharges at $z = 0$ into a gas space pressure-equalized with the cover gas, so $P_{drain} = \rho_{Ar} g z_{top} \approx 6$ Pa. With this value, the empty loop is in exact equilibrium at zero flow.

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/drain_law link=false

**Outflow limiter.** Salt cannot leave a branch faster than the branch can supply it. If the outflow from a branch exceeds $\rho A \max(s, 0)/t_{lim}$, with $t_{lim} = 0.1$ s, the excess is relaxed away with a very short time constant $\tau = 10^{-8}$ s (a stiff penalty). The inventory equations remain an exact mass balance, so $s$ approaches zero without overshooting:

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/branchA_empty link=false

**Cover-gas plenum.** The plenum pressure $P_{top}$ is the outlet pressure of branch A and the inlet pressure of branch B, so a plenum deficit would hold the salt up. The gas is treated as an isothermal ideal gas with inventory $G = (P_{gas} + P_{top}) V_{gas}$, where $V_{gas}$ is the plenum volume (178.46 in$^3$) plus the emptied volume of both branches. The argon mass flow controller (MFC) and a vent set the balance:

$$
\frac{d G}{d t} = R T \left(\dot m_{MFC,excess} - C_{vent} P_{top}\right), \qquad P_{top} = \frac{G}{V_{gas}} - P_{gas}
$$

The baseline MFC flow is vented before the drain, so only the excess over the baseline enters the balance. The excess follows a trapezoid fitted to the measured MFC flow, rising from 0.1 to 0.5 SLPM at the drain start, held for 270 s. The vent is a linear conductance $C_{vent}$ that passes flow in both directions. Its value is not known. The measured plenum pressure changes by about 2 torr or less for a 0.4 SLPM change in MFC flow, so the data only give a lower bound, $C_{vent} \gtrsim 4.5 \times 10^{-8}$ kg/(s Pa). With the value used here the plenum pressure stays within a few torr of its initial value, so the plenum does not control the drain rate, which is set by $K_d$.

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/G_balance link=false

**Outflow limiter.** Salt cannot leave a branch faster than the branch can supply it. If the outflow from a branch exceeds $\rho A \max(s, 0)/t_{lim}$, with $t_{lim} = 0.1$ s, the excess is removed by a stiff penalty with time constant $\tau = 10^{-8}$ s. The penalty must be stiff: with a looser value (0.01 s) a small residual force sustained a leak that drove $s$ below zero. A small undershoot of order $10^{-4}$ m can remain at the end of the drain:

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=ScalarKernels/branchA_empty link=false

**Regime switch.** The `drain_switch` control swaps the closed-loop constraints for the drain-regime equations at the pump trip. Before the drain, `s_a`, `s_b`, `Pj`, `dPB`, `G` and `Ptop` are held at their initial values, and the closed-loop pump kernel is active. The only energy kernels that change with time are the heaters, switched off by `heaters_switch` at the heater trip, and the effective loss coefficients of legs 6 and 7.

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=Controls link=false

## Time Stepping

!style halign=left
Three time steppers are combined, and MOOSE takes the smallest step any of them proposes:

- **`event_refined`** ([FunctionDT](FunctionDT.md)): $\Delta t = \min(\Delta t_{max}, \Delta t_{min} + 0.2\,d)$, where $d$ is the distance to the nearest event (including $t = 0$). Step sizes therefore change by about 20% per step approaching and leaving each event. Here $\Delta t_{min} = 0.1$ s and $\Delta t_{max} = 300$ s.
- **`event_times`** ([TimeSequenceStepper](TimeSequenceStepper.md)): makes steps land exactly on the pump trip and the heater trip.
- **`level_limited`** ([PostprocessorDT](PostprocessorDT.md)): during the drain, limits the step so that no leg's liquid fraction changes by more than `dphi_max` = 0.05 per step. The allowed change in salt length (`ds_max_a`, `ds_max_b`) accounts for the free surface crossing into the next leg, and dividing it by the current rate of change of $s$ gives the step limit `dt_level`.

The controls run at `TIMESTEP_BEGIN`, with $t$ equal to the end time of the step about to be solved. A tolerance `event_tol` ensures that the step ending exactly on an event is still solved with the pre-event configuration.

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i start=# ---- time stepping ---- end=[FluidProperties] link=false

## Executioner

!style halign=left
The [Transient](executioners/Transient.md) executioner uses PJFNK with an LU preconditioner and automatic scaling. PJFNK is required, not merely convenient. The AD Jacobian omits some coupling terms in the momentum kernels, as well as the dependence of the liquid fractions on $s$, because these are computed by postprocessors. The matrix-free Jacobian-vector products recover both. With `NEWTON`, the first time step fails to converge. The absolute nonlinear tolerance is relaxed to $10^{-6}$ and the minimum time step lowered to $10^{-7}$ s, because the last few millimetres of salt drain in very small steps and the solve otherwise fails to converge at the end of the drain.

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i block=Executioner link=false

## Results

!style halign=left id=results
The CSV output contains every scalar variable in [tab:variables] and three [Postprocessors](syntax/Postprocessors/index.md) that are used in the comparison with the measurements:

- the volumetric flow rate of branch A, `flowrateLPM`;
- the free-surface elevations `z_a` and `z_b` of the two branches.

All other postprocessors (the leg temperatures, the salt density, the liquid fractions, and the time-step limiter quantities) feed kernels or the time stepper and are not written to the CSV. The script `MSTTE_temperature_plotting.py` compares the outer-wall temperatures `Two1`-`Two7` with the thermocouple measurements, after shifting the measured time axis by about 165 s so that the pump trip coincides with the first measured response.

The model reproduces the measured hold at 550 $^\circ$C before the pump trip and, with larger errors, the cooldown after the heaters are switched off. [tab:rms] lists the root-mean-square difference between the predicted outer-wall temperatures and the thermocouple averages for each leg. The errors are largest for the heated legs between the drain and the heater trip, where the measurements sag below the setpoint but the model does not. The legs 6 and 7 coefficients and the maximum heater flux were fitted to the same data, so these numbers are in-sample.

!table id=tab:rms caption=Root-mean-square difference between predicted and measured outer-wall temperatures in $^\circ$C. The measured time axis is shifted by 165 s.
| Leg | Before the trip (3000-7000 s) | Drain to heater trip (7500-12900 s) | Cooldown (13500-30000 s) | Tail (30000-70000 s) |
| :-- | :-- | :-- | :-- | :-- |
| 1 | 0.8 | 16.8 | 30.4 | 29.1 |
| 2 | 1.4 | 7.4 | 17.5 | 5.5 |
| 4 | 0.5 | 41.8 | 19.7 | 10.2 |
| 5 | 0.8 | 29.9 | 20.4 | 12.2 |
| 6 | 0.5 | 6.0 | 8.0 | 8.2 |
| 7 | 4.5 | 4.8 | 11.8 | 6.9 |

!! TODO: add the comparison against the MSTTE coastdown/drain measurements, for example:
!! !media <plotting script>
!!   image_name=MSTTE_drain.png
!!   id=fig:mstte_drain
!!   caption=Predicted and measured temperatures during the MSTTE pump coastdown and drain.
!!   style=width:70%;margin-bottom:2%;margin-left:auto;margin-right:auto;

## Assumptions and Limitations

!style halign=left
- The drain exits at $z = 0$ into a gas space pressure-equalized with the cover gas. A drain line that descends into the tank would add siphon head.
- Argon buoyancy and natural convection in the gas-filled legs are suppressed by design.
- The drain time depends on the drain-path loss coefficient $K_d$, the pump rundown time $\tau_{pump}$ and the plenum vent conductance $C_{vent}$. None of these is measured, and the experimental drain time is not known.
- After the drain the heated legs are still held at the setpoint by the heater model, because the heater has enough power. The measurements show a sag of 25-55 $^\circ$C in several heated legs that the model does not reproduce. The thermocouples on a single leg also disagree with each other (some stay at the setpoint while others fall), which a single wall node per leg cannot represent.
- The reduced loss coefficients on legs 6 and 7 before the heater trip are empirical. They stand in for heat paths that are not modelled.
- Leg 3 is not compared with the data. Its measured temperature is already below the setpoint before the trip.
- The model does not include residual salt films on the walls, the effect of pipe diameter on the free surface in the shallow inclined legs (1, 5, 7 and 8), or thermal radiation inside the pipe after the drain.
- The last few millimetres of salt, which drain at the end of the drain, are under-resolved in time. The salt inventory is conserved to a few percent, and a small undershoot of $s$ remains.

## Input Files

!style halign=left
The complete input file for this example is [!file](/MSTTE_model_open_drain.i).

!listing test/tests/MSTTE_model/MSTTE_model_open_drain.i

!bibtex bibliography