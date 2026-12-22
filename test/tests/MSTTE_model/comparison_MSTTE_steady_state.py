"""Compare the MSTTE steady-state simulation with the experimental data.

Two comparisons are made, both with a Root Mean Square Percentage Error (RMSPE):

1. Outer-wall temperatures of legs 1-7 against the thermocouples (TC) mounted on each leg.
2. Salt flow rate against the estimate from the elbow flow meter of the Copenhagen Atomics loop.

The elbow flow meter measures the pressure difference between the outside (extrados) and the
inside (intrados) of a pipe bend. The volumetric flow rate follows from Bernoulli's equation
with a drag coefficient C_D (Taylor et al., 1954):

    Q = A * sqrt(2 * dP / (rho * C_D))

Two drag-coefficient correlations are used, with x = R / r (R: bend radius, r: pipe inner radius):

    Eq. (2)  C_D = 16 x / [(x^2 - 1) ln((x + 1) / (x - 1))]^2
    Eq. (3)  C_D = x / [(x^2 - 1) (x - sqrt(x^2 - 1))]^2

The simple 1-D correlation, Eq. (1) C_D = 4 / x, is a low-fidelity estimate and is not used.
The equation numbers follow the MSTTE report.

The script reads the gold files of the case. It writes the figures and the RMSPE table in
the folder of the script.
"""

import os

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

# Changes working directory to script directory (for consistent MooseDocs usage)
script_folder = os.path.dirname(__file__)
os.chdir(script_folder)

# ===============================================================================
# Input data
SIMULATION_FILE = "gold/MSTTE_model_steady_state_out.csv"
THERMOCOUPLE_FILE = "gold/MSTTE_experimental_data.csv"
ELBOW_FILE = "gold/MSTTE_elbow_pressure_data.csv"

# ===============================================================================
# Constants and parameters
KELVIN_TO_CELSIUS = 273.15  # K
BAR_TO_PA = 1.0e5  # Pa/bar
M3_PER_S_TO_LPM = 1000.0 * 60.0  # (L/min)/(m^3/s)
INCH_TO_M = 0.0254  # m/in

# Time windows used for the RMSPE [s]. The thermocouples start the experiment at room
# temperature and heat up; the pump starts about 180 s after the start of the (shifted) elbow log.
# The windows exclude these start-up periods, which the steady-state model does not describe.
TEMPERATURE_WINDOW_START = 3600.0  # s
FLOW_WINDOW_START = 1000.0  # s

# FLiNaK density, rho = c0 - c1 T [kg/m^3], with T in K (same as FlinakFluidProperties)
FLINAK_RHO_C0 = 2729.0  # kg/m^3
FLINAK_RHO_C1 = 0.73  # kg/m^3/K

# Elbow flow meter geometry of the CA loop
PIPE_OUTER_DIAMETER = 38.0e-3  # m
PIPE_WALL_THICKNESS = 1.2e-3  # m
BEND_RADIUS_NOMINAL = 1.50 * INCH_TO_M  # m
BEND_RADIUS_MIN = 1.47 * INCH_TO_M  # m
BEND_RADIUS_MAX = 1.57 * INCH_TO_M  # m
PIPE_INNER_RADIUS = PIPE_OUTER_DIAMETER / 2.0 - PIPE_WALL_THICKNESS  # m
PIPE_FLOW_AREA = np.pi * PIPE_INNER_RADIUS**2  # m^2

# Thermocouples used for the wall temperature of each leg of the model.
# TC13-2 and the TC10 group are not used. In the earlier analysis of this data, TC13-2 was
# compared with the fluid and inner-wall temperatures of leg 6, and TC10 was not assigned to a leg.
THERMOCOUPLES = {
    1: [f"TC{n}-{k}" for n in (1, 2, 3, 4) for k in (1, 2, 3)],
    2: [f"TC{n}-{k}" for n in (5, 6) for k in (1, 2, 3)],
    # TC7-1 and TC7-4 are on the ends of a flange. They do not represent the pipe wall temperature
    # and are not used.
    3: [f"TC7-{k}" for k in (2, 3)],
    4: [f"TC8-{k}" for k in (1, 2, 3)],
    5: [f"TC9-{k}" for k in (1, 2, 3)],
    6: [f"TC{n}-{k}" for n in (11, 12) for k in (1, 2, 3)] + ["TC13-1", "TC13-3"],
    7: [f"TC{n}-{k}" for n in (14, 15) for k in (1, 2, 3)],
}


def drag_coefficient(equation, x):
    """Drag coefficient of an elbow flow meter, from Taylor et al. (1954).

    Args:
        equation (int): equation number, 2 (log) or 3 (square)
        x (float, ndarray): ratio of bend radius to pipe inner radius (-)

    Returns:
        float, ndarray: drag coefficient (-)
    """
    if equation == 2:
        return 16.0 * x / ((x**2 - 1.0) * np.log((x + 1.0) / (x - 1.0))) ** 2
    if equation == 3:
        return x / ((x**2 - 1.0) * (x - np.sqrt(x**2 - 1.0))) ** 2
    raise ValueError(f"Unknown equation number: {equation}")


def elbow_flow_rate(dP, T, equation, bend_radius):
    """Volumetric flow rate from the pressure difference of the elbow flow meter.

    Args:
        dP (float, ndarray): pressure difference, outside minus inside of the bend (Pa)
        T (float, ndarray): salt temperature (K)
        equation (int): drag coefficient equation number
        bend_radius (float): centerline bend radius (m)

    Returns:
        float, ndarray: volumetric flow rate (L/min)
    """
    rho = FLINAK_RHO_C0 - FLINAK_RHO_C1 * T  # kg/m^3
    C_D = drag_coefficient(equation, bend_radius / PIPE_INNER_RADIUS)
    Q = PIPE_FLOW_AREA * np.sqrt(2.0 * np.clip(dP, 0.0, None) / (rho * C_D))  # m^3/s
    return Q * M3_PER_S_TO_LPM


def rmspe(simulation, reference):
    """Root mean square percentage error of the simulation relative to the reference (%)."""
    return 100.0 * np.sqrt(np.mean(((simulation - reference) / reference) ** 2))


# ===============================================================================
# Read data
sim = pd.read_csv(SIMULATION_FILE)
tc = pd.read_csv(THERMOCOUPLE_FILE)
elbow = pd.read_csv(ELBOW_FILE)

results = []  # rows of the RMSPE table

# ===============================================================================
# Outer-wall temperatures
tc = tc[tc["time"] >= TEMPERATURE_WINDOW_START]
fig, axes = plt.subplots(4, 2, figsize=(10, 11))
axes = axes.flatten()
all_sim, all_exp = [], []
for leg, names in THERMOCOUPLES.items():
    ax = axes[leg - 1]
    sim_C = sim[f"Two{leg}"] - KELVIN_TO_CELSIUS  # C
    sim_at_tc = np.interp(tc["time"], sim["time"], sim_C)  # C
    for name in names:
        ax.plot(tc["time"], tc[name], ".", ms=2, color="tab:gray", alpha=0.6)
    ax.plot([], [], ".", color="tab:gray", label="Thermocouples")
    leg_sim = np.concatenate([sim_at_tc] * len(names))
    leg_exp = np.concatenate([tc[name].to_numpy() for name in names])
    leg_error = rmspe(leg_sim, leg_exp)
    all_sim.append(leg_sim)
    all_exp.append(leg_exp)
    ax.plot(
        sim["time"], sim_C, color="tab:blue", label=f"TMAP8 (RMSPE = {leg_error:.2f}%)"
    )
    ax.set_title(f"Leg {leg}")
    ax.set_ylabel("Outer-wall temperature (C)")
    ax.legend(fontsize=7)
    ax.grid(alpha=0.3)
    results.append(
        {
            "quantity": f"Outer-wall temperature, leg {leg}",
            "comparison": ", ".join(names),
            "RMSPE (%)": leg_error,
        }
    )
total_error = rmspe(np.concatenate(all_sim), np.concatenate(all_exp))
results.append(
    {
        "quantity": "Outer-wall temperature, legs 1-7",
        "comparison": "all thermocouples",
        "RMSPE (%)": total_error,
    }
)
axes[7].axis("off")
axes[7].text(0.0, 0.5, f"All legs: RMSPE = {total_error:.2f}%", fontsize=11)
for ax in axes[5:7]:
    ax.set_xlabel("Time (s)")
axes[4].set_xlabel("Time (s)")
fig.suptitle(
    f"Comparison for t >= {TEMPERATURE_WINDOW_START:.0f} s (RMSPE on the Celsius scale)"
)
fig.tight_layout()
fig.savefig("MSTTE_steady_state_temperatures.png", dpi=200)
plt.close(fig)

# ===============================================================================
# Flow rate
dP = (elbow["ElbowOutside01_bar"] - elbow["ElbowInside01_bar"]) * BAR_TO_PA  # Pa
T_salt = elbow["TankSide_degC"] + KELVIN_TO_CELSIUS  # K
window = elbow["time"] >= FLOW_WINDOW_START
sim_flow_at_elbow = np.interp(elbow["time"], sim["time"], sim["flowrateLPM"])  # L/min

fig, ax = plt.subplots(figsize=(7, 4.5))
colors = {2: "tab:green", 3: "tab:red"}
for equation in (2, 3):
    nominal = elbow_flow_rate(dP, T_salt, equation, BEND_RADIUS_NOMINAL)
    # A larger bend radius gives a larger x and a larger C_D, hence a lower flow rate.
    low = elbow_flow_rate(dP, T_salt, equation, BEND_RADIUS_MAX)
    high = elbow_flow_rate(dP, T_salt, equation, BEND_RADIUS_MIN)
    error = rmspe(sim_flow_at_elbow[window], nominal[window])
    ax.fill_between(elbow["time"], low, high, color=colors[equation], alpha=0.2, lw=0)
    ax.plot(
        elbow["time"],
        nominal,
        "--",
        lw=0.8,
        color=colors[equation],
        label=f"Elbow meter, Eq. ({equation}) (RMSPE = {error:.1f}%)",
    )
    results.append(
        {
            "quantity": "Flow rate",
            "comparison": f"Elbow flow meter, Eq. ({equation})",
            "RMSPE (%)": error,
        }
    )
ax.plot(sim["time"], sim["flowrateLPM"], color="tab:blue", lw=2, label="TMAP8")
ax.axvline(FLOW_WINDOW_START, color="k", ls=":", lw=0.8)
ax.text(FLOW_WINDOW_START, 5, " RMSPE window", fontsize=8)
ax.set_xlabel("Time (s)")
ax.set_ylabel("Flow rate (L/min)")
ax.set_ylim(0, 180)
ax.legend(fontsize=8, loc="lower right")
ax.grid(alpha=0.3)
fig.tight_layout()
fig.savefig("MSTTE_steady_state_flow_rate.png", dpi=200)
plt.close(fig)

# ===============================================================================
# RMSPE table
table = pd.DataFrame(results)
table.to_csv("MSTTE_steady_state_rmspe.csv", index=False, float_format="%.3f")
print(table.to_string(index=False, float_format=lambda v: f"{v:.2f}"))
