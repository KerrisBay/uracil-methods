
data {
  int<lower=1> N_sample;

  // LC-MS calibration
  int<lower=2> N_cal;
  vector<lower=0>[N_cal] x_cal_nom;
  vector[N_cal] y_cal;

  // LC-MS unknown samples
  vector[N_sample] y_unk;

  // CE standard addition
  int<lower=1> N_sa;
  array[N_sa] int<lower=1, upper=N_sample> sample_id;
  real<lower=0> s_nom;
  vector<lower=0>[N_sa] v;
  vector[N_sa] y_sa;

  // Initial sample volumes
  vector<lower=0>[N_sample] V0;

  // Relative uncertainty of U+3 stock
  real<lower=0> stock_rel_sd;
}

parameters {
  // Shared U+3 stock concentration
  real log_stock_scale;

  // Plasma concentrations (CE reference scale)
  vector[N_sample] log_C;

  // Relative LC-MS bias
  real delta;

  // LC-MS calibration
  real a_lcms;
  real<lower=0> b_lcms;
  real<lower=0> sigma_lcms;

  // CE calibration
  real a_ce;
  real<lower=0> b_ce;
  real<lower=0> sigma_ce;
}

transformed parameters {
  real stock_scale;
  real S_true;

  vector[N_sample] C;
  vector[N_sample] C_lcms;

  vector[N_cal] x_cal;

  vector[N_sa] c_total;

  stock_scale = exp(log_stock_scale);
  S_true = s_nom * stock_scale;

  C = exp(log_C);

  // LC-MS method-specific concentrations
  C_lcms = C * exp(delta);

  // Actual U+3 calibration concentrations
  x_cal = x_cal_nom * stock_scale;

  // CE standard-addition concentrations
  for (j in 1:N_sa) {
    int i = sample_id[j];

    c_total[j] =
      (C[i] * V0[i] + S_true * v[j]) /
      (V0[i] + v[j]);
  }
}

model {
  // -----------------------------------------------
  // Priors
  // -----------------------------------------------

  log_stock_scale ~ normal(0, stock_rel_sd);

  log_C ~ normal(log(2), 1);

  delta ~ normal(0, 0.2);

  // Calibration parameters
  a_lcms ~ normal(0, 1);
  b_lcms ~ lognormal(log(1), 1);
  sigma_lcms ~ exponential(10);

  a_ce ~ normal(0, 1);
  b_ce ~ lognormal(log(0.1), 1);
  sigma_ce ~ exponential(10);

  // -----------------------------------------------
  // LC-MS likelihood
  // -----------------------------------------------

  // U+3/U+6 calibration
  y_cal ~ normal(
    a_lcms + b_lcms * x_cal,
    sigma_lcms
  );

  // Native U/U+6 unknown samples
  y_unk ~ normal(
    a_lcms + b_lcms * C_lcms,
    sigma_lcms
  );

  // -----------------------------------------------
  // CE standard-addition likelihood
  // -----------------------------------------------

  y_sa ~ normal(
    a_ce + b_ce * c_total,
    sigma_ce
  );
}

generated quantities {
  vector[N_sample] C_ce;
  vector[N_sample] delta_C;
  vector[N_sample] ratio_C;
  vector[N_sample] relative_difference;

  real geometric_bias;

  C_ce = C;

  geometric_bias = exp(delta);

  for (i in 1:N_sample) {
    delta_C[i] = C_lcms[i] - C_ce[i];

    ratio_C[i] = C_lcms[i] / C_ce[i];

    relative_difference[i] =
      2 * (C_lcms[i] - C_ce[i]) /
      (C_lcms[i] + C_ce[i]);
  }
}

