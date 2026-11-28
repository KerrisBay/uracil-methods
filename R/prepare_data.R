
library(here)
library(tidyverse)

set.seed(123)

# --------------------------------------------------
# 1. Experimental design
# --------------------------------------------------

N_sample <- 20
N_cal <- 6
N_add <- 6

# Nominal U+3 stock concentration
S_nom <- 100

# Relative uncertainty of the stock concentration
stock_rel_sd <- 0.02

# Initial sample volume (mL)
V0 <- rep(1, N_sample)

# Nominal U+3 concentrations in LC-MS calibrators
x_cal_nom <- c(0, 0.25, 0.5, 1, 2, 4)

# Standard addition volumes (mL)
v_add <- c(0, 0.005, 0.01, 0.025, 0.05, 0.1)

# --------------------------------------------------
# 2. True parameters (simulation only)
# --------------------------------------------------

# Actual stock concentration relative to nominal
stock_scale_true <- exp(
  rnorm(1, 0, stock_rel_sd)
)

S_true <- S_nom * stock_scale_true

# Plasma concentrations
C_true <- runif(N_sample, 0.5, 5)

# Relative LC-MS bias (log scale)
delta_true <- 0.10

# LC-MS calibration
a_lcms <- 0.02
b_lcms <- 0.8
sigma_lcms <- 0.015

# CE standard-addition response
a_ce <- 0.05
b_ce <- 0.15
sigma_ce <- 0.015

# --------------------------------------------------
# 3. LC-MS calibration data
# --------------------------------------------------

x_cal <- x_cal_nom * stock_scale_true

y_cal <- rnorm(
  N_cal,
  a_lcms + b_lcms * x_cal,
  sigma_lcms
)

# --------------------------------------------------
# 4. LC-MS unknown samples
# --------------------------------------------------

C_lcms_true <- C_true * exp(delta_true)

y_unk <- rnorm(
  N_sample,
  a_lcms + b_lcms * C_lcms_true,
  sigma_lcms
)

# --------------------------------------------------
# 5. CE standard addition data
# --------------------------------------------------

sa_data <- crossing(
  sample_id = seq_len(N_sample),
  addition = seq_len(N_add)
) |>
  mutate(
    V0 = V0[sample_id],
    v = v_add[addition],
    s = S_nom,
    
    # Actual final concentration
    c_total = (
      C_true[sample_id] * V0 +
        S_true * v
    ) / (V0 + v),
    
    y_sa = rnorm(
      n(),
      a_ce + b_ce * c_total,
      sigma_ce
    )
  )

# --------------------------------------------------
# 6. Data for Stan
# --------------------------------------------------

stan_data <- list(
  N_sample = N_sample,
  
  N_cal = N_cal,
  x_cal_nom = x_cal_nom,
  y_cal = y_cal,
  
  y_unk = y_unk,
  
  N_sa = nrow(sa_data),
  sample_id = sa_data$sample_id,
  s_nom = S_nom,
  v = sa_data$v,
  y_sa = sa_data$y_sa,
  
  V0 = V0,
  
  stock_rel_sd = stock_rel_sd
)

# Keep the simulation truth separately
truth <- list(
  C = C_true,
  C_lcms = C_lcms_true,
  delta = delta_true,
  stock_scale = stock_scale_true
)


dir.create(here("data"), showWarnings = FALSE, recursive = TRUE)
saveRDS(stan_data, here("data", "stan_data.rds"))

message("Wrote data/stan_data.rds")
