# Molten Salt Tritium Transport Experiment: Pump Coastdown and Gravity Drain

This example uses MOOSE's Thermal Hydraulics Module (THM) [Path-Integrated Incompressible Flow Model](modules/thermal_hydraulics/theory_manual/path_integrated_incompressible_model/index.md) to simulate a pump coastdown and gravity drain of the FLiNaK salt loop in the Molten Salt Tritium Transport Experiment (MSTTE) at Idaho National Laboratory (INL) [!citep](fuerst2025mstte). MSTTE is a forced-convection fluoride salt loop built to measure hydrogen isotope permeation through structural materials in flowing salt. It provides semi-integral validation data for tritium transport codes used in molten salt reactor and fusion blanket analysis [!citep](fuerst2025mstte).

The simulated transient has three stages:

1. The loop starts at steady state with the pump running and the external test-section walls heated to 550 $^\circ$C.
2. At $t = 7200$ s the pump trips and the loop coasts down to natural circulation, still full of salt.
3. At $t = 13000$ s the heaters are switched off and the drain valve opens. The salt drains by gravity into the salt tank, argon cover gas replaces it, and the empty pipework cools toward ambient.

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
| 1 | 0.611 | up, 5$^\circ$ incline | HIS, two elbows, two ports | heated, then room ambient |
| 2 | 0.427 | vertical up | permeation test section below the vacuum chamber | heated, then room ambient |
| 3 | 0.359 | vertical up | permeation test section inside the vacuum chamber | heated, then room ambient (`test_HTC`) |
| 4 | 0.103 | vertical up | permeation test section above the vacuum chamber | heated, then room ambient |
| 5 | 0.356 | up, 5$^\circ$ incline | top leg to the highest point, $z_{top} = 0.973$ m | heated, then room ambient |
| 6 | 0.797 | vertical down | return line | room ambient |
| 7 | 0.076 | down, 5$^\circ$ incline | return line | room ambient |
| 8 | 1.630 | down to the drain port | furnace piping and pump | furnace ambient (`furnace_ambient.csv`) |

The elevation change of leg 8 is computed as whatever closes the loop exactly, rather than taken from the measured value of $-0.1697$ m. The two differ by only $3.3 \times 10^{-5}$ m. Even so, the mismatch would leave a small net head around the loop and, after the drain, drive a spurious flow of argon between the two branches.

[tab:loop_params] lists the main input parameters. All areas, perimeters and lengths are computed once at the top of the input file and passed to every kernel:

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i start=# ---- geometry [m] ---- end=height_change1 = link=false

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
| Outer-wall heat transfer coefficient to ambient | 1.5 | W/(m$^2$ K) |
| Outer-wall heat transfer coefficient to ambient, leg 3 | 6.0 | W/(m$^2$ K) |
| Room temperature | 293.15 | K |
| Drain-line loss coefficient, $K_d$ | 5.0 | n/a |
| Pump trip time | 7200 | s |
| Heater trip and valve opening time | 13000 | s |
| Valve opening ramp | 5 | s |

The legs 7-8 wall-conduction spacing (`harmonic_length78`) includes an extra 2.0 m, which represents the insulation between leg 7 and the furnace.

## Nomenclature

!style halign=left
[tab:variables] lists the scalar variables used in this example. The temperature variables are repeated once per leg ($i = 1, \ldots, 8$).

!table id=tab:variables caption=Nomenclature of scalar variables.
| Variable | Description | Units |
| :-- | :-- | :-- |
| `m1` | Mass flow rate in legs 1-5 (branch A); positive from the drain port toward the top | kg/s |
| `m2` | Mass flow rate in legs 6-8 (branch B); positive from the top toward the drain port | kg/s |
| `m3` | Drain flow rate, $\dot m_3 = \dot m_2 - \dot m_1$; positive out of the loop | kg/s |
| `dPc` | Pressure change across legs 1-5; characteristic loop pressure drop while the valve is closed | Pa |
| `dPB` | Pressure change across legs 6-8 (drain regime only) | Pa |
| `Pj` | Junction gauge pressure at the drain port, relative to the cover gas (drain regime only) | Pa |
| `s_a`, `s_b` | Salt column length of branch A and branch B, measured along the pipe from the drain port | m |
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

While the valve is closed, $\phi_i = 1$ and every object returns pure FLiNaK properties.

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=FluidProperties link=false

The pipe wall is SS316, represented by [ThermalSS316Properties](ThermalSS316Properties.md):

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=SolidProperties link=false

## Governing Equations and Scalar Kernels

!style halign=left
This example solves the discretized Path-Integrated Incompressible Flow Model equations derived in the [theory manual](modules/thermal_hydraulics/theory_manual/path_integrated_incompressible_model/index.md). The momentum kernels use a salt-equivalent velocity $v = \dot m/(\rho_{ref} A)$, with FLiNaK as the reference fluid. Hydrostatic head and friction losses use the blended density $\rho_i$ of each leg. Inertia is weighted by $\rho_i/\rho_{ref}$, so a gas-filled leg contributes almost no inertia. The `fp` parameter of both momentum kernels takes one fluid-property object per leg.

### Closed-loop regime (valve closed)

1. **Loop momentum balance.** Legs 1-5 use [ADIncompressibleMomentumSPScalarKernel](IncompressibleMomentumSPScalarKernel.md) to solve for `m1`. Legs 6-8 use [ADCoupledPressureIncompressibleMomentumSPScalarKernel](CoupledPressureIncompressibleMomentumSPScalarKernel.md) to solve for `dPc`, which closes the circuit. A [ParsedODEKernel](ParsedODEKernel.md) enforces `m2 = m1`, and another holds `m3 = 0`. The pump acts on leg 8. Two copies of the legs 6-8 kernel exist, one with the steady pump pressure rise and one without. A [ConditionalFunctionEnableControl](ConditionalFunctionEnableControl.md) switches between them at the pump trip:

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/branchA_mom link=false

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/CA_leg_pump_on link=false

   The legs 1-5 kernel (`branchA_mom`) stays active for the whole run. In the drain regime it serves as the branch-A momentum equation, with `dPc` set by the junction pressure.

2. **Leg energy balance.** [ADIncompressibleEnergySPScalarKernel](IncompressibleEnergySPScalarKernel.md) governs each fluid temperature. Inputs are the upstream and downstream temperatures, the leg's mass flow rate (`m1` for legs 1-5, `m2` for legs 6-8), and convective exchange with the inner wall. The heat transfer coefficient comes from a Dittus-Boelter correlation (`ADDittusBoelterHTCFunctorMaterial`) evaluated with the leg's blended properties. Every energy and inner-wall kernel sets `heat_transfer_bulk_temperature = node`, so the fluid-wall exchange uses the node temperature $T_i$ rather than an average of the inlet and outlet temperatures. This keeps the fluid temperature bounded by the wall temperatures once the flow stops after the drain:

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/temp1 link=false

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=FunctorMaterials/h1 link=false

3. **Inner wall conjugate heat transfer.** [ADPipeInnerWallTemperatureScalarKernel](PipeInnerWallTemperatureScalarKernel.md) solves for each leg's inner wall temperature from three contributions: radial conduction to the outer wall node, axial conduction to the neighbouring inner wall nodes, and convection with the fluid:

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/innerwalltemp1 link=false

4. **Outer wall boundary condition.**
   - **Legs 1-5, while heated:** a [ParsedODEKernel](ParsedODEKernel.md) holds the outer wall at 823.15 K, which represents the heat tape.
   - **Legs 1-5, after the heater trip:** `heaters_switch` replaces it with [ADPipeOuterWallAmbientTemperatureScalarKernel](PipeOuterWallAmbientTemperatureScalarKernel.md) plus its time derivative. This applies convective loss to room air, with leg 3 using the higher `test_HTC`.
   - **Legs 6 and 7:** always lose heat to room air.
   - **Leg 8:** exchanges heat with the measured furnace ambient temperature `leg8_ambientT`, a [PiecewiseLinear](PiecewiseLinear.md) function read from `furnace_ambient.csv`.

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/heatedouterwalltemp1 link=false

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/unheatedouterwalltemp1 link=false

   !listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/outerwalltemp8 link=false

### Two-branch drain regime (valve open) id=drain

!style halign=left
When the valve opens, argon enters at the top of the loop ($z_{top}$), and the loop splits into two hydraulically separate branches that share only the junction pressure $P_j$ at the drain port:

- **branch A:** legs 1-5, flow $\dot m_1$, which is negative while draining;
- **branch B:** legs 8, 7, 6, measured upward from the drain port, with flow $\dot m_2$.

**Salt inventory.** The salt held in each branch is tracked as a salt column length $s$ (salt volume divided by flow area), measured along the branch from the drain port. Because the equations are linear in $s$, backward Euler has exactly one solution even where the pipe slope changes between legs:

$$
\frac{d s_a}{d t} = \frac{\dot m_1}{\rho A}, \qquad \frac{d s_b}{d t} = -\frac{\dot m_2}{\rho A}
$$

**Liquid fractions.** The liquid fraction of leg $i$, which starts at position $s_{lo,i}$ along its branch, is

$$
\phi_i = \min\left(1, \max\left(0, \frac{s - s_{lo,i}}{L_i}\right)\right)
$$

These fractions drive the `BlendedFluidProperties` objects, and through them the head, friction, inertia, heat capacity and heat transfer of each partly filled leg. The salt lengths (`len_a`, `len_b`) and the fractions (`phi1_pp`-`phi8_pp`) are postprocessors executed on `LINEAR`, that is, before every residual evaluation. The hydrostatic head is therefore implicit in $s$. A head lagged by one time step makes the U-tube oscillation between the two branches unstable once $\omega\,\Delta t > 2$, which happens near the end of the drain:

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=Postprocessors/phi1_pp link=false

**Branch momentum.** Branch A reuses `branchA_mom`. Branch B uses a second [ADIncompressibleMomentumSPScalarKernel](IncompressibleMomentumSPScalarKernel.md) on legs 6-8, which has no pump term, so the pump must trip before the valve opens. Their pressure changes, written as outlet minus inlet along the flow direction, are prescribed from the junction pressure as $\Delta P_A = 0 - P_j$ (`dPc`) and $\Delta P_B = P_j - 0$ (`dPB`), where 0 is the cover-gas gauge pressure. Mass conservation at the junction gives $\dot m_3 = \dot m_2 - \dot m_1$.

**Drain line.** The junction pressure follows from the drain-line loss law

$$
P_j - P_{drain} = \beta\,\frac{K_d}{2 \rho A_d^2 \max(v, v_{min})^2}\,\dot m_3 \sqrt{\dot m_3^2 + \epsilon^2},
\qquad \beta = \begin{cases} 1 & \dot m_3 > 0 \\ K_{back} & \dot m_3 \le 0 \end{cases}
$$

The terms are:

- $v$: the valve opening, which ramps linearly from 0 to 1 over 5 s;
- $K_{back} = 10^4$: makes the drain act as a check valve;
- $\epsilon$: smooths the expression near $\dot m_3 = 0$;
- $P_{drain}$: the gauge pressure at the drain exit. The drain discharges at $z = 0$ into a gas space pressure-equalized with the cover gas, so $P_{drain} = \rho_{Ar} g z_{top} \approx 6$ Pa. With this value, the empty loop is in exact equilibrium at zero flow.

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/drain_law link=false

**Outflow limiter.** Salt cannot leave a branch faster than the branch can supply it. If the outflow from a branch exceeds $\rho A \max(s, 0)/t_{lim}$, with $t_{lim} = 0.1$ s, the excess is relaxed away with time constant $\tau = 0.01$ s. The inventory equations remain an exact mass balance, so $s$ approaches zero without overshooting:

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=ScalarKernels/branchA_empty link=false

**Regime switch.** The `valve_switch` control swaps the closed-loop constraints for the drain-regime equations at the valve opening time. While the valve is closed, `s_a`, `s_b`, `Pj` and `dPB` are held at their initial values. No energy kernel is switched by the regime change. Only the heater switch on legs 1-5 changes the energy equations.

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=Controls link=false

## Time Stepping

!style halign=left
Three time steppers are combined, and MOOSE takes the smallest step any of them proposes:

- **`event_refined`** ([FunctionDT](FunctionDT.md)): $\Delta t = \min(\Delta t_{max}, \Delta t_{min} + 0.2\,d)$, where $d$ is the distance to the nearest event (including $t = 0$). Step sizes therefore change by about 20% per step approaching and leaving each event. Here $\Delta t_{min} = 0.1$ s and $\Delta t_{max} = 300$ s.
- **`event_times`** ([TimeSequenceStepper](TimeSequenceStepper.md)): makes steps land exactly on the pump trip and the valve opening.
- **`level_limited`** ([PostprocessorDT](PostprocessorDT.md)): during the drain, limits the step so that no leg's liquid fraction changes by more than `dphi_max` = 0.05 per step. The allowed change in salt length (`ds_max_a`, `ds_max_b`) accounts for the free surface crossing into the next leg, and dividing it by the current rate of change of $s$ gives the step limit `dt_level`.

The controls run at `TIMESTEP_BEGIN`, with $t$ equal to the end time of the step about to be solved. A tolerance `event_tol` ensures that the step ending exactly on an event is still solved with the pre-event configuration.

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i start=# ---- time stepping ---- end=[FluidProperties] link=false

## Executioner

!style halign=left
The [Transient](executioners/Transient.md) executioner uses PJFNK with an LU preconditioner and automatic scaling. PJFNK is required, not merely convenient. The AD Jacobian omits some coupling terms in the momentum kernels, as well as the dependence of the liquid fractions on $s$, because these are computed by postprocessors. The matrix-free Jacobian-vector products recover both. With `NEWTON`, the first time step fails to converge.

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i block=Executioner link=false

## Results

!style halign=left id=results
The CSV output contains every scalar variable in [tab:variables] and the following [Postprocessors](syntax/Postprocessors/index.md):

- `temp1`-`temp8`, together with `mintemp`, `maxtemp` and `avetemp`;
- the salt density `rho` and the volumetric flow rate `flowrateLPM`;
- the free-surface elevations `z_a` and `z_b` of the two branches;
- the step-limiter quantities.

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
- The model does not include residual salt films on the walls, the effect of pipe diameter on the free surface in the shallow inclined legs (1, 5, 7 and 8), or thermal radiation inside the pipe after the drain.
- The last few centimetres of salt, which drain during the final 2 s or so, are under-resolved in time. This does not affect the predicted temperatures.

## Input Files

!style halign=left
The complete input file for this example is [!file](/MSTTE_model_open_drain.i).

!listing test/tests/MSTTE_open_drain/MSTTE_model_open_drain.i

!bibtex bibliography