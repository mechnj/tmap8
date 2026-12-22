# Molten Salt Tritium Transport Experiment: Steady-State Thermal Hydraulics

This example uses the Thermal Hydraulics Module (THM) of MOOSE, with its [Path-Integrated Incompressible Flow Model](modules/thermal_hydraulics/theory_manual/path_integrated_incompressible_model/index.md), to simulate steady-state operation of the FLiNaK salt loop of the Molten Salt Tritium Transport Experiment (MSTTE) at Idaho National Laboratory (INL) [!citep](fuerst2025mstte).
MSTTE is a forced-convection fluoride salt loop.
It measures the permeation of hydrogen isotopes through structural materials in flowing salt.
It provides semi-integral validation data for tritium transport codes used in molten salt reactor and fusion blanket analysis [!citep](fuerst2025mstte).

This case models the flow and the heat transfer only.
It does not model tritium transport.
The thermal-hydraulic model provides the flow rate and the temperature field that a tritium transport model needs.
Tritium transport will be added to this case as the experiment matures.

In the simulated state, the pump runs at a constant pressure rise.
PID-controlled heaters hold the outer wall of the test section at 550 $^\circ$C.
The simulation starts from an estimated steady state and runs for 7200 s.
The case compares the result with the thermocouple and flow meter data of the experiment.

A single input file is provided: [!file](MSTTE_model_steady_state.i).
It reads the furnace ambient temperature history from `furnace_ambient.csv`.

## Experimental Loop Description

!style halign=left
MSTTE is built by mating a Copenhagen Atomics pumped salt loop with an external test section [!citep](fuerst2025mstte):

- **Copenhagen Atomics loop.** It holds the salt tank, pump, flow meter and pressure gauge inside a furnace rated to 700 $^\circ$C, within an inert argon enclosure.
  The tank holds 56 kg of FLiNaK (LiF-NaF-KF, 46.5-11.5-42 mol%), and the pump delivers 50 to 300 L/min.
- **External test section.** It contains the hydrogen injection system (HIS), the permeation test section, and a plenum at the top of the loop.

The test-section tubing is SS316 with an outer diameter of 38.1 mm and a wall thickness of 3.05 mm.
Mineral-insulated heat tape heats all salt-contacting components, inside 76.2 mm insulating jackets.
All horizontally oriented components are tilted by 5$^\circ$ [!citep](fuerst2025mstte).

The salt leaves the pump through the lower port and enters the HIS.
The HIS has three closed-end SS316 tubes inserted into the flow path.
The salt then rises through the permeation test section, a vertical 902 mm tube with a 356 mm vacuum chamber around its central portion.
From there, it passes along the top leg to the plenum.
It then descends back to the tank return port [!citep](fuerst2025mstte).

## Model Description

!style halign=left
The model represents the loop with eight flow legs.
Each leg has one fluid node and two wall nodes.
The leg lengths and elevation changes follow the as-built loop.
Legs 1-5 form the external test section, from the pump exit up to the top of the loop.
Legs 6-8 return the salt to the furnace.
Leg 8 lumps together the furnace-side piping and the pump.

!table id=tab:legs caption=Flow legs of the MSTTE model, listed in flow order.
| Leg | Length [m] | Orientation | Contents | Outer-wall boundary condition |
| :-- | :-- | :-- | :-- | :-- |
| 1 | 0.611 | up, 5$^\circ$ incline | HIS, two elbows, two ports | PID heater, loss to room ambient |
| 2 | 0.427 | vertical up | permeation test section below the vacuum chamber | PID heater, loss to room ambient |
| 3 | 0.359 | vertical up | permeation test section inside the vacuum chamber | PID heater, loss to room ambient (`test_HTC`) |
| 4 | 0.103 | vertical up | permeation test section above the vacuum chamber | PID heater, loss to room ambient |
| 5 | 0.356 | up, 5$^\circ$ incline | top leg to the highest point of the loop | PID heater, loss to room ambient |
| 6 | 0.797 | vertical down | return line | no heater, loss to room ambient |
| 7 | 0.076 | down, 5$^\circ$ incline | return line | no heater, loss to room ambient |
| 8 | 1.630 | down to the lowest point | furnace piping and pump | no heater, furnace ambient (`furnace_ambient.csv`) |

The model computes the elevation change of leg 8 as the value that closes the loop exactly.
The measured value is $-0.1697$ m.
The two values differ by only $3.3 \times 10^{-5}$ m.
Even so, the difference would leave a small net head around the loop and drive a spurious flow.

The input file computes all areas, perimeters and lengths once at the top, and passes them to every kernel:

!listing test/tests/MSTTE_model/MSTTE_model_steady_state.i start=# ---- geometry [m] ---- end=height_change1 = link=false

[tab:loop_params] lists the main input parameters.

!table id=tab:loop_params caption=Main parameters of the MSTTE steady-state model.
| Parameter | Value | Units |
| :-- | :-- | :-- |
| Pipe outer diameter | 0.0381 | m |
| Pipe wall thickness | 0.00305 | m |
| Incline of near-horizontal legs | 5 | deg |
| Pipe roughness | 1.5 $\times 10^{-5}$ | m |
| Reference pressure | 1.082 $\times 10^{5}$ | Pa |
| Salt and heater setpoint temperature | 823.15 | K |
| Pump pressure rise | 153349.2 | Pa |
| Outer-wall heat transfer coefficient to ambient, $h_{amb}$ (tuned) | 0.5 | W/(m$^2$ K) |
| Outer-wall heat transfer coefficient to ambient, leg 3 | 6.0 | W/(m$^2$ K) |
| Room temperature | 293.15 | K |
| Heater maximum flux, $q_{max}$ (fitted) | 1250 | W/m$^2$ |
| Heater proportional gain, $K_p$ | 1000 | W/(m$^2$ K) |
| Heater integral time, $T_i$ | 300 | s |
| Heater derivative time, $T_d$ | 5 | s |

The pump pressure rise comes from the experimental log of the pump test.
The value of $h_{amb}$ is tuned.
The measured wall temperatures of legs 6 and 7 are close to 550 $^\circ$C, so these legs lose little heat.
The heaters can hold the setpoint for any $h_{amb}$ from 0.05 to 0.75 W/(m$^2$ K).
The thermocouple data cannot distinguish between these values, because the RMSPE is the same for all of them.
For $h_{amb}$ near 1.0 W/(m$^2$ K) or higher, the heaters reach $q_{max}$, and the loop does not reach a steady state.
The value $q_{max}$ is a fitted parameter, and the heater of leg 3 reaches this limit in the simulation.

## Nomenclature

!style halign=left
[tab:variables] lists the scalar variables used in this example.
The temperature variables repeat once for each leg $i$ ($i = 1, \ldots, 8$).

!table id=tab:variables caption=Nomenclature of scalar variables.
| Variable | Description | Units |
| :-- | :-- | :-- |
| `m1` | Mass flow rate in legs 1-5 | kg/s |
| `m2` | Mass flow rate in legs 6-8; equal to `m1` in the closed loop | kg/s |
| `dPc` | Pressure change across legs 6-8, which closes the loop | Pa |
| `Ih1`-`Ih5` | Integral state of the heater controller on leg $i$ | K |
| `Tfh1`-`Tfh5` | Filtered outer-wall temperature for the derivative term of the heater controller on leg $i$ | K |
| `T1`-`T8` | Fluid temperature of leg $i$ | K |
| `Twi1`-`Twi8` | Inner-surface wall temperature of leg $i$ | K |
| `Two1`-`Two8` | Outer-surface wall temperature of leg $i$ | K |

## Fluid and Solid Properties

!style halign=left
[FlinakFluidProperties](FlinakFluidProperties.md) provides the FLiNaK properties.
The salt fills all legs, so every kernel uses FLiNaK directly:

!listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=FluidProperties link=false

[ThermalSS316Properties](ThermalSS316Properties.md) provides the properties of the SS316 pipe wall:

!listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=SolidProperties link=false

## Governing Equations and Scalar Kernels

!style halign=left
This example solves the discretized Path-Integrated Incompressible Flow Model equations of the [theory manual](modules/thermal_hydraulics/theory_manual/path_integrated_incompressible_model/index.md).
The momentum kernels use the velocity $v = \dot m/(\rho_{ref} A)$, with FLiNaK as the reference fluid.

1. **Loop momentum balance.** Legs 1-5 use [ADIncompressibleMomentumSPScalarKernel](ADIncompressibleMomentumSPScalarKernel.md) to solve for `m1`.
   Legs 6-8 use [ADCoupledPressureIncompressibleMomentumSPScalarKernel](ADCoupledPressureIncompressibleMomentumSPScalarKernel.md) to solve for `dPc`, which closes the loop.
   A [ParsedODEKernel](ParsedODEKernel.md) enforces `m2 = m1`.
   The pump acts on leg 8 with a constant pressure rise:

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/legs1_5_mom link=false

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/legs6_8_mom link=false

2. **Leg energy balance.** [ADIncompressibleEnergySPScalarKernel](ADIncompressibleEnergySPScalarKernel.md) governs each fluid temperature.
   The inputs are the upstream and downstream temperatures, the mass flow rate of the leg, and the convective exchange with the inner wall.
   A Dittus-Boelter correlation (`ADDittusBoelterHTCFunctorMaterial`) gives the heat transfer coefficient.
   The energy kernels and the inner-wall kernels set `use_fluid_node_temp = true`.
   The fluid-wall exchange then uses the node temperature $T_i$, not the average of the inlet and outlet temperatures:

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/temp1 link=false

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=FunctorMaterials/h1 link=false

3. **Inner wall conjugate heat transfer.** [ADPipeInnerWallTemperatureScalarKernel](ADPipeInnerWallTemperatureScalarKernel.md) solves for the inner wall temperature of each leg.
   It includes radial conduction to the outer wall node, axial conduction to the neighboring inner wall nodes, and convection with the fluid:

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/innerwalltemp1 link=false

4. **Outer wall boundary condition.** Every outer-wall node has a time-derivative kernel, axial and radial conduction, and a loss to ambient through [ADPipeOuterWallAmbientTemperatureScalarKernel](ADPipeOuterWallAmbientTemperatureScalarKernel.md):
   - **Legs 1-5:** a PID-controlled heater adds a source term to the outer-wall equation (see below).
   - **Legs 1, 2, 4, 5, 6 and 7:** the loss uses the coefficient `ambient_HTC`.
     Leg 3 uses the higher coefficient `test_HTC`.
   - **Leg 8:** the leg exchanges heat with the measured furnace ambient temperature `leg8_ambientT`.
     This is a [PiecewiseLinear](PiecewiseLinear.md) function read from `furnace_ambient.csv`.

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/outerwalltemp1 link=false

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/outerwalltemp8 link=false

5. **Heater controller.** Each heater on legs 1-5 is a PID controller with a power limit.
   It measures the local outer-wall temperature $T_{wo}$ and applies a heat flux to the outer wall surface:

   $$
   q = \min\left(q_{max}, \max(0, u)\right), \qquad u = K_p\left[e + I - T_d\,\frac{T_{wo} - T_f}{\tau_f}\right], \qquad e = T_{set} - T_{wo}
   $$

   Here, $I$ is the integral state.
   $T_f$ is a first-order filtered measurement of $T_{wo}$, so the derivative term acts on the measurement.
   Two scalar variables hold the two states, and each has its own kernel:

   $$
   \frac{d I}{d t} = \frac{e}{T_i} + \frac{q - u}{K_p T_t}, \qquad \tau_f \frac{d T_f}{d t} = T_{wo} - T_f
   $$

   The second term in $dI/dt$ is a back-calculation anti-windup with the tracking time $T_t$.
   The heaters cannot cool, so $q \ge 0$.
   The source term enters the outer-wall equation as $-q P_o / (\rho c_p A_o)$ in K/s, with the SS316 density and heat capacity correlations.
   The integral state starts at the value that gives the steady heater flux `heater_q0`, so the start-up has no large transient.

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/heater1 link=false

   !listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=ScalarKernels/Ih1_rhs link=false

## Time Stepping and Executioner

!style halign=left
The [FunctionDT](FunctionDT.md) time stepper sets $\Delta t = \min(\Delta t_{max}, \Delta t_{min} + 0.2\,t)$.
The time step is small at the start and grows to 300 s.
The simulation ends at 7200 s.

The [Transient](executioners/Transient.md) executioner uses PJFNK with an LU preconditioner and automatic scaling.
PJFNK is required.
The AD Jacobian omits some coupling terms in the momentum kernels.
The matrix-free Jacobian-vector products recover these terms.

!listing test/tests/MSTTE_model/MSTTE_model_steady_state.i block=Executioner link=false

## Results

!style halign=left id=results
The case reaches a steady state well before 7200 s.
At 7200 s, the flow rate is 133.3 L/min.
The mass flow rate changes by less than $10^{-8}$ kg/s over the last time step.
The average temperature changes by less than $10^{-4}$ K over the last time step.
The outer-wall temperature is 550.0 $^\circ$C on the heated legs 1, 2, 4 and 5.
It is 549.2 $^\circ$C on leg 3, because the heater of leg 3 reaches $q_{max}$.

The script [!file](comparison_MSTTE_steady_state.py) compares the simulation with two sets of measurements.
It reads the gold files of the case and calculates the root mean square percentage error (RMSPE).

### Wall temperatures

The thermocouples (TC) on the legs give the measured outer-wall temperatures.
The thermocouples start at room temperature and heat up, so the comparison starts at 3600 s.
The thermocouples `TC7-1` and `TC7-4` on leg 3 are on the ends of a flange.
They do not represent the pipe wall temperature, so the comparison excludes them.
The comparison also excludes `TC13-2` and the `TC10` group.
In the earlier analysis of this data, `TC13-2` was compared with the fluid and inner-wall temperatures of leg 6, and `TC10` was not assigned to a leg.
The RMSPE uses the temperature on the Celsius scale.
[tab:rmspe_temperature] lists the results, and [fig:temperatures] shows the comparison.

!table id=tab:rmspe_temperature caption=RMSPE between the simulated outer-wall temperature and the thermocouple measurements for $t \geq 3600$ s.
| Leg | Thermocouples | RMSPE [%] |
| :-- | :-- | :-- |
| 1 | TC1-TC4 | 0.39 |
| 2 | TC5, TC6 | 0.46 |
| 3 | TC7-2, TC7-3 | 1.94 |
| 4 | TC8 | 0.22 |
| 5 | TC9 | 0.77 |
| 6 | TC11, TC12, TC13-1, TC13-3 | 0.42 |
| 7 | TC14, TC15 | 1.16 |
| 1-7 | all of the above | 0.74 |

!media comparison_MSTTE_steady_state.py
  image_name=MSTTE_steady_state_temperatures.png
  id=fig:temperatures
  caption=Simulated outer-wall temperature of each leg (solid line) and the thermocouple measurements (points) for $t \geq 3600$ s.
  style=width:70%;margin-bottom:2%;margin-left:auto;margin-right:auto;

### Flow rate

The Copenhagen Atomics loop has an elbow flow meter.
This meter measures the pressure difference $\Delta P$ between the outside and the inside of a pipe bend.
A drag coefficient $C_D$ and the Bernoulli equation give the volumetric flow rate:

$$
Q = A \sqrt{\frac{2 \Delta P}{\rho C_D}}
$$

Here, $A$ is the flow area of the pipe, and $\rho$ is the density of FLiNaK from [FlinakFluidProperties](FlinakFluidProperties.md) at the measured salt temperature.
Two published correlations give $C_D$ as a function of $x = R/r$, where $R$ is the centerline bend radius and $r$ is the inner radius of the pipe:

$$
C_{D,\log} = \frac{16 x}{\left[(x^2 - 1) \ln\frac{x+1}{x-1}\right]^2}, \qquad C_{D,\mathrm{sqrt}} = \frac{x}{\left[(x^2 - 1)\left(x - \sqrt{x^2 - 1}\right)\right]^2}
$$

The first correlation is a 2D correlation without disturbances.
The second correlation is exact for circular geometry, also without disturbances.
A simple 1D correlation, $C_D = 4/x$, also exists.
It is a low-fidelity estimate, so this case does not use it.
The correlations come from water experiments in cast iron elbows.
The error is expected to be larger for molten salt.
The elbow meter assumes negligible rotational velocity, which means no Dean vortices.
Therefore, the elbow meter gives an estimate of the flow rate, not a precise measurement.

The pipe at the elbow has an outer diameter of 38 mm and a wall thickness of 1.2 mm.
The nominal bend radius is 1.5 in.
The shaded bands in [fig:flow_rate] show the effect of the bend radius tolerance from 1.47 to 1.57 in.
The pump starts about 180 s after the start of the shifted elbow log.
The elbow log and the thermocouple log use different clocks.
This case shifts the time of the elbow log by 564 s, so the end of steady pump operation aligns with 7200 s.
The flow rate comparison starts at 1000 s, after the start-up of the pump.

!table id=tab:rmspe_flow caption=RMSPE between the simulated flow rate and the elbow flow meter estimate for $t \geq 1000$ s.
| Drag coefficient | RMSPE [%] |
| :-- | :-- |
| Eq. (2), log | 6.38 |
| Eq. (3), sqrt | 4.52 |

!media comparison_MSTTE_steady_state.py
  image_name=MSTTE_steady_state_flow_rate.png
  id=fig:flow_rate
  caption=Simulated flow rate (solid line) and the flow rate estimated from the elbow flow meter (dashed lines). The shaded bands show the bend radius tolerance.
  style=width:70%;margin-bottom:2%;margin-left:auto;margin-right:auto;

The simulated flow rate is constant.
The elbow meter estimate increases slowly from about 130 to 143 L/min with Eq. (3).
A steady-state model with a constant pump pressure rise cannot reproduce this trend.
The simulation starts at an initial mass flow rate of 0.1 kg/s, which explains the initial rise in [fig:flow_rate].

## Assumptions and Limitations

!style halign=left
- The salt fills the whole loop.
  The model has no gas, no free surface, and no plenum.
- The pump pressure rise is constant.
  The model does not describe the start-up of the pump.
- The coefficient $h_{amb}$ is tuned, and the thermocouple data cannot distinguish between values from 0.05 to 0.75 W/(m$^2$ K).
- The maximum heater flux $q_{max}$ is a fitted parameter.
  The heater of leg 3 reaches this limit, so the outer wall of leg 3 is 0.8 K below the setpoint.
- The model has one wall node per leg.
  Thermocouples on the same leg disagree with each other by several kelvin, and the model cannot represent this difference.
- The thermocouples start at room temperature, and the model starts at the setpoint.
  The comparison therefore starts at 3600 s.
- The elbow flow meter estimate depends on the correlation, the bend radius, and the density of the salt.
  It is not a precise measurement of the flow rate.
- The model does not include tritium transport.

## Input Files

!style halign=left
The complete input file for this example is [!file](/MSTTE_model_steady_state.i).
The test specification is [!file](/MSTTE_model/tests).

!listing test/tests/MSTTE_model/MSTTE_model_steady_state.i

!bibtex bibliography
