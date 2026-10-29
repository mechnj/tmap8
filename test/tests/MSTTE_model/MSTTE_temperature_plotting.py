import pandas as pd
import matplotlib.pyplot as plt

# ---------------------------------------------------------------- data
dfsim = pd.read_csv('MSTTE_model_open_drain_out.csv')

# Kelvin -> Celsius conversions: Two1..7 -> TwoC1..7, Twi1..7 -> TwiC1..7, T1..7 -> TC1..7
for i in range(1, 8):
    dfsim[f'TwoC{i}'] = dfsim[f'Two{i}'] - 273.15
    dfsim[f'TwiC{i}'] = dfsim[f'Twi{i}'] - 273.15
    dfsim[f'TC{i}'] = dfsim[f'T{i}'] - 273.15

dfexp = pd.read_excel('EXPERIMENTAL_DATA.xlsx')

PUMP_OFF = 7200
HEATERS_OFF = 13000


def add_markers(ax):
    ax.axvline(x=PUMP_OFF, color='red', linestyle=':', label='pump off')
    ax.axvline(x=HEATERS_OFF, color='green', linestyle=':', label='heaters off')


def finish(ax, ylabel):
    add_markers(ax)
    ax.set_xlabel('Time')
    ax.set_ylabel(ylabel)
    ax.legend()


def sim_vs_exp(sim_col, sim_label, exp_cols):
    """Simulation line (solid) plus experimental thermocouples (dashed)."""
    ax = dfsim.plot('time', sim_col, label=sim_label)
    for col in exp_cols:
        ax = dfexp.plot('time', col, ax=ax, label=col, style='--')
    finish(ax, 'Temperature [C]')
    plt.savefig(sim_label+'.png')


# ---------------------------------------------------------------- plots
# Two1 vs TC1-TC4 (3 each)
sim_vs_exp('TwoC1', 'Two1',
           [f'TC{n}-{k}' for n in (1, 2, 3, 4) for k in (1, 2, 3)])

# Two2 vs TC5, TC6
sim_vs_exp('TwoC2', 'Two2',
           [f'TC{n}-{k}' for n in (5, 6) for k in (1, 2, 3)])

# Two3 vs TC7 (4 sensors)
sim_vs_exp('TwoC3', 'Two3', [f'TC7-{k}' for k in (1, 2, 3, 4)])

# Two4 vs TC8
sim_vs_exp('TwoC4', 'Two4', [f'TC8-{k}' for k in (1, 2, 3)])

# Two5 vs TC9
sim_vs_exp('TwoC5', 'Two5', [f'TC9-{k}' for k in (1, 2, 3)])

# Two6 vs TC11, TC12, TC13 (TC13-2 is plotted separately below)
sim_vs_exp('TwoC6', 'Two6',
           [f'TC{n}-{k}' for n in (11, 12) for k in (1, 2, 3)]
           + ['TC13-1', 'TC13-3'])

# Two7 vs TC14, TC15
sim_vs_exp('TwoC7', 'Two7',
           [f'TC{n}-{k}' for n in (14, 15) for k in (1, 2, 3)])

# Flow rate
ax = dfsim.plot('time', 'flowrateLPM')
finish(ax, 'Flow rate [LPM]')
plt.savefig('flow_rate.png')

# Twi6, T6 vs TC13-2
ax = dfsim.plot('time', 'TwiC6', label='Twi6')
ax = dfsim.plot('time', 'TC6', ax=ax, label='T6')
ax = dfexp.plot('time', 'TC13-2', ax=ax, label='TC13-2', style='--')
finish(ax, 'Temperature [C]')
plt.savefig('fluid_temp.png')

# Salt levels
ax = dfsim.plot('time', 'z_a', label='lower_leg_level')
ax = dfsim.plot('time', 'z_b', ax=ax, label='upper_leg_level')
finish(ax, 'Salt_height [m]')
plt.savefig('salt_height.png')
