//* This file is part of the MOOSE framework
//* https://mooseframework.inl.gov
//*
//* All rights reserved, see COPYRIGHT for full restrictions
//* https://github.com/idaholab/moose/blob/master/COPYRIGHT
//*
//* Licensed under LGPL 2.1, please see LICENSE for details
//* https://www.gnu.org/licenses/lgpl-2.1.html

#include "ADIncompressibleFluidSpeciesTransportSPScalarKernel.h"

// MOOSE includes
#include "ScalarCoupleable.h"

registerMooseObject("TMAP8App", ADIncompressibleFluidSpeciesTransportSPScalarKernel);

InputParameters
ADIncompressibleFluidSpeciesTransportSPScalarKernel::validParams()
{
  InputParameters params = ADIncompressibleEnergySPScalarKernel::validParams();
  params.addClassDescription(
      "Implements a generic mass transport solve over a 1D flow path segment.");
  params.addCoupledVar("temperature",
                       {},
                       "Fluid temperature in segment. Takes a "
                       "scalar variable name");
  params.addCoupledVar("upstream_concentration",
                       {},
                       "Concentration of primary species upstream of current segment. Takes a "
                       "scalar variable name");
  params.addCoupledVar("downstream_concentration",
                       {},
                       "Concentration of primary species downstream of current segment. Takes a "
                       "scalar variable name");
  params.addCoupledVar(
      "precursors",
      {},
      "Concentration of species that decay directly into primary molecular/atomic species. Takes a "
      "list of scalar variable names");
  params.addCoupledVar("wall_dissociated_atoms",
                       {},
                       "Concentration of dissociated atoms in the wall that form the molecular "
                       "primary species or are the atomic primary species. Takes a "
                       "list of scalar variable names");
  params.addParam<std::vector<MooseFunctorName>>(
      "precursor_half_lives",
      std::vector<MooseFunctorName>({}),
      "Half lives of species that decay into primary molecular or atomic species [s]. Takes a "
      "vector of functors.");
  params.addParam<MooseFunctorName>("half_life",
                                    "primary molecular or atomic species half life [s].");
  params.addRequiredParam<std::string>("fluid_type",
                                       "Define fluid type with regard to dissolved species state. "
                                       "Accepted values: solvent, metal, gas");
  params.addRequiredParam<MooseFunctorName>("species_diffusivity",
                                            "Diffusivity of primary"
                                            "molecular or atomic species in fluid [m^2/s]");
  params.addParam<MooseFunctorName>("fluid_solubility",
                                    "fluid solubility coefficient [mol/Pa*m^3]"
                                    "(Henry's solubility coefficient is all we need for the fluid, "
                                    "since the wall is always assumed to be metallic).");
  params.addParam<MooseFunctorName>(
      "dissociation_coeff",
      0.0,
      "dissociation coefficient for primary molecular species at surface."
      "Only used if fluid type is gas. [mol/Pa*m^2*s].");
  params.addParam<MooseFunctorName>(
      "recombination_coeff",
      0.0,
      "recombination coefficient for primary molecular species consisting of two atomic species "
      "(coupled variables)."
      "Only used if fluid type is gas. [m^4/s].");
  params.addParam<std::vector<MooseFunctorName>>(
      "wall_solubility",
      std::vector<MooseFunctorName>({}),
      "wall solubility coefficient(s) [mol/Pa*m^3] or [mol/Pa^0.5*m^3]"
      "(Henry's if fluid type is metal [atomic primary species], Sievert's for solvents/gases "
      "[molecular primary species]).");
  params.addParam<bool>("is_homonuclear",
                        true,
                        "Whether primary molecular species is a homonuclear molecule. Does nothing "
                        "if fluid type is metal.");
  params.addParam<MooseFunctorName>(
      "equilibrium_constant", "equilibrium constant for primary non-monatomic molecular species.");

  return params;
}

ADIncompressibleFluidSpeciesTransportSPScalarKernel::
    ADIncompressibleFluidSpeciesTransportSPScalarKernel(const InputParameters & parameters)
  : Base(parameters),
    _T(ScalarCoupleable::adCoupledScalarValue("temperature")),
    _Cup(ScalarCoupleable::adCoupledScalarValue("upstream_concentration")),
    _Cdown(ScalarCoupleable::adCoupledScalarValue("downstream_concentration")),
    _n_precursors(ScalarCoupleable::coupledScalarComponents("precursors")),
    _precursors(_n_precursors),
    _n_diss(ScalarCoupleable::coupledScalarComponents("wall_dissociated_atoms")),
    _diss(_n_diss),
    _precursorHLs(
        this->template getParam<std::vector<MooseFunctorName>>("precursor_half_lives").size()),
    _primaryHL(this->template getFunctor<ADReal>("half_life")),
    _fluid_type(this->template getParam<std::string>("fluid_type")),
    _diffus(this->template getFunctor<ADReal>("species_diffusivity")),
    _fluid_sol(this->template getFunctor<ADReal>("fluid_solubility")),
    _dissoc(this->template getFunctor<ADReal>("dissociation_coeff")),
    _recomb(this->template getFunctor<ADReal>("recombination_coeff")),
    _wall_sol(_n_diss),
    _is_homonuc(this->template getParam<bool>("is_homonuclear")),
    _equib(this->template getFunctor<ADReal>("equilibrium_constant"))
{
  auto & PHL_names = MooseBase::getParam<std::vector<MooseFunctorName>>("precursor_half_lives");
  auto & wallsol_names = MooseBase::getParam<std::vector<MooseFunctorName>>("wall_solubility");
  if (_n_precursors != PHL_names.size())
  {
    mooseError("Must provide consistent number of precursors and precursor half lives!");
  }
  for (const auto j : make_range(_n_precursors))
  {
    _precursors[j] = &(ScalarCoupleable::adCoupledScalarValue("precursors", j));
    _precursorHLs[j] = &(this->template getFunctor<ADReal>(PHL_names[j]));
  }
  if (_n_diss != wallsol_names.size())
  {
    mooseError("Must provide consistent number of dissociated atoms and wall solubilities!");
  }
  for (const auto j : make_range(_n_diss))
  {
    _diss[j] = &(ScalarCoupleable::adCoupledScalarValue("wall_dissociated_atoms", j));
    _wall_sol[j] = &(this->template getFunctor<ADReal>(wallsol_names[j]));
  }
}

ADReal
ADIncompressibleFluidSpeciesTransportSPScalarKernel::computeQpResidual()
{
  ADReal mass_residual = 0;
  const Moose::PointArg arg = {Point(1, 2, 3)};
  const int i = 0;
  const auto state = _is_implicit ? Moose::currentState() : Moose::oldState();
  // start by getting fluid properties
  const auto in = 1.0 / 2.0 * (1 - _m[i] / sqrt(_m[i] * _m[i] + 1.0e-08)) * _Tdown[i] +
                  1.0 / 2.0 * (1 + _m[i] / sqrt(_m[i] * _m[i] + 1.0e-08)) * _Tup[i];
  // Bulk temperature seen by the wall: segment average or node temperature
  const bool node_bulk = getParam<bool>("use_fluid_node_temp");
  const auto Tm = node_bulk ? ADReal(_T[i]) : ADReal((_T[i] + in) / 2);
  const auto P = _Pref(arg, state);
  const auto mu = _fp.mu_from_p_T(P, Tm);
  const auto rho = _fp.rho_from_p_T(P, Tm);
  const auto rho_ref = _fp_ref ? _fp_ref->rho_from_p_T(P, Tm) : rho;

  // Decide flow regime for MTC
  const auto Dh = 4.0 * _area(arg, state) / _perimeter(arg, state);
  const auto G = _m[i] * _m[i] / sqrt(_m[i] * _m[i] + 1.0e-08) / _area(arg, state);
  const auto Re = G * Dh / mu;
  const auto Sc = mu / rho / _diffus(arg, state);
  // Mass transfer to fluid (Linton-Sherwood)
  const auto KT = 0.023 * pow(Re, 0.8) * pow(Sc, 1.0 / 3.0) * _diffus(arg, state) / Dh;
  ADReal Jm = 0.0;
  if (_fluid_type == "gas")
  {
    if (_recomb(arg, state) != 0.0 && _dissoc(arg, state) != 0.0)
    {
      if (_is_homonuc)
      {
        Jm = 2.0 * _recomb(arg, state) * pow((*(_diss[0]))[i], 2);
      }
      else
      {
        Jm = 1.0;
        for (const auto j : make_range(_n_diss))
        {
          Jm = (*(_diss[j]))[i] * Jm;
        }
        Jm = 2.0 * _recomb(arg, state) * Jm;
      }
      Jm = Jm - _dissoc(arg, state) * _u[i] / _fluid_sol(arg, state);
    }
    else
    {
      mooseError("Can't handle equilibrium case for gas yet.");
    }
  }
  else if (_fluid_type == "metal")
  {
    Jm = KT * ((*(_wall_sol[0]))(arg, state) / _fluid_sol(arg, state) * (*(_diss[0]))[i] - _u[i]);
  }
  else if (_fluid_type == "solvent")
  {
    if (_is_homonuc)
    {
      Jm = 2 * KT *
           (_fluid_sol(arg, state) * pow((*(_diss[0]))[i] / (*(_wall_sol[0]))(arg, state), 2) -
            _u[i]);
    }
    else
    {
      Jm = 1.0;
      for (const auto j : make_range(_n_diss))
      {
        Jm = (*(_diss[j]))[i] / (*(_wall_sol[j]))(arg, state) * Jm;
      }
      Jm = sqrt(_equib(arg, state)) * Jm;
      Jm = Jm - _u[i];
      Jm = KT / 1.380649E-23 / 6.022E+23 / _T[i] * Jm;
    }
  }
  // Advection component
  mass_residual += (_m[i] / 2.0 * (1 - _m[i] / sqrt(_m[i] * _m[i] + 1.0e-08)) * _Cdown[i] -
                    _m[i] / 2.0 * (1 + _m[i] / sqrt(_m[i] * _m[i] + 1.0e-08)) * _Cup[i] +
                    _m[i] * _m[i] / sqrt(_m[i] * _m[i] + 1.0e-08) * _u[i]) /
                   _length(arg, state) / _area(arg, state) / rho_ref;
  // Precursor decay
  for (const auto j : make_range(_n_precursors))
  {
    mass_residual -= (*(_precursors[j]))[i] * log(2) / (*(_precursorHLs[j]))(arg, state);
  }
  // Primary species decay
  mass_residual += _u[i] * log(2) / _primaryHL(arg, state);
  // Wall mass transfer
  mass_residual -= Jm * _perimeter(arg, state) / _area(arg, state);

  return mass_residual;
}

Real
ADIncompressibleFluidSpeciesTransportSPScalarKernel::computeQpJacobian()
{
  mooseError("Internal error, calling computeQpJacobian in AD class.");
  return 0.0;
}
