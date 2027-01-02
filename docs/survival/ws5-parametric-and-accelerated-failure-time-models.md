# Time-to-Event (Survival) Analysis in R (Part 5): Parametric and Accelerated Failure Time Models

<script>
// load MathJax for this page, unless the site already does
if (!window.MathJax) {
  window.MathJax = { tex: { inlineMath: [['\\(', '\\)']], displayMath: [['\\[', '\\]']] } };
  var mj = document.createElement('script');
  mj.src = 'https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml.js';
  mj.async = true;
  document.head.appendChild(mj);
}
</script>
<button id="toggle-optional-code">Show all optional code</button>
<script>
document.addEventListener('DOMContentLoaded', function () {
  var btn = document.getElementById('toggle-optional-code');
  if (!btn) return;
  btn.addEventListener('click', function () {
    var blocks = document.querySelectorAll('details.code-nonessential');
    var openAll = Array.prototype.some.call(blocks, function (d) { return !d.open; });
    blocks.forEach(function (d) { d.open = openAll; });
    btn.textContent = openAll ? 'Hide optional code' : 'Show all optional code';
  });
});
</script>

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
knitr::opts_chunk$set(echo = TRUE,
                      eval = TRUE,
                      attr.source = 'custom-style="CodeDark"')

suppressPackageStartupMessages({
  library(survival)  # for survival modelling (coxph, survreg)
  library(dplyr)     # for data wrangling
  library(ggplot2)   # for plotting
  library(patchwork) # for side-by-side plots
})

options(tidyverse.quiet = TRUE)
```

</details>

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
survdat   <- readRDS("./survival_workshop_data.rds")
constants <- survdat$constants
raw       <- survdat$raw
```

</details>

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
analysis <- raw |>
  mutate(
    time   = as.numeric(date_last_contact - date_considered) / constants$days_per_month,
    status = as.integer(outcome == "Relapsed")
  ) |>
  arrange(date_considered) |>
  mutate(group = relevel(factor(group), ref = "placebo"),
         stage = factor(stage, levels = c("I", "II", "III")))

# survreg() works on log(time), so it rejects follow-up times of zero
analysis_pos <- analysis |> filter(time > 0)
```

</details>

<style type="text/css">
.aside-box {
  padding: 15px;
  margin: 10px 0;
  border-left: 5px solid #3b82f6;
  background-color: rgba(59, 130, 246, 0.10);
  border-radius: 4px;
  color: inherit;
}
.aside-box-title {
  font-weight: bold;
  color: #3b82f6;
  margin-top: 0;
  cursor: pointer;
}
details.aside-box {
  padding: 8px 15px;
}
details.aside-box[open] > summary {
  margin-bottom: 10px;
}
details.code-nonessential {
  margin: 10px 0;
  border-left: 5px solid #9ca3af;
  background-color: rgba(156, 163, 175, 0.08);
  border-radius: 4px;
  padding: 4px 12px;
}
details.code-nonessential > summary {
  cursor: pointer;
  font-size: 0.9em;
  color: #6b7280;
  font-weight: bold;
}
details.code-nonessential[open] > summary {
  margin-bottom: 6px;
}
#toggle-optional-code {
  font-size: 0.85em;
  padding: 4px 10px;
  border: 1px solid #9ca3af;
  border-radius: 4px;
  background: transparent;
  color: inherit;
  cursor: pointer;
}
.intro-box {
  background-color: #f0f4f8;
  border-left: 5px solid #2c7bb6;
  padding: 15px 20px;
  margin-bottom: 20px;
  border-radius: 4px;
}
</style>

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
km_df <- function(fit) {
  s <- summary(fit, censored = TRUE)
  strata <- if (is.null(s$strata)) "All patients" else sub(".*=", "", as.character(s$strata))
  d <- data.frame(time = s$time, surv = s$surv, lower = s$lower, upper = s$upper,
                  n.risk = s$n.risk, n.event = s$n.event, n.censor = s$n.censor,
                  strata = strata)
  start <- data.frame(time = 0, surv = 1, lower = 1, upper = 1,
                      n.risk = NA, n.event = 0, n.censor = 0,
                      strata = unique(strata))
  bind_rows(start, d) |> arrange(strata, time)
}
```

</details>

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
full_mod  <- as.formula("Surv(time, status) ~ group + I(age / 10) + sex + stage + log2(biomarker)")
group_mod <- as.formula("Surv(time, status) ~ group")

# full covariate fits
cox_f_fit   <- coxph(full_mod, data = analysis_pos)
weib_f_fit  <- survreg(full_mod, data = analysis_pos, dist = "weibull")
km_f        <- survfit(full_mod, data = analysis_pos)

# group only fits for demonstration purposes
cox_group   <- coxph(group_mod, data = analysis_pos)
weib_group  <- survreg(group_mod, data = analysis_pos, dist = "weibull")
km_group    <- survfit(group_mod, data = analysis_pos)


# one row per treatment group, for predictions
ind <- data.frame(group = factor(levels(analysis_pos$group),
                                levels = levels(analysis_pos$group)))

# a named patient profile
nd <- data.frame(group     = factor(levels(analysis_pos$group), levels = levels(analysis_pos$group)),
                 age       = 60,
                 sex       = "Female",
                 stage     = factor("II", levels = levels(analysis_pos$stage)),
                 biomarker = median(analysis_pos$biomarker))
```

</details>

<div class="intro-box" markdown="1">

**Where we left off:**

- *Cox model* $$h(t \mid x) = h_0(t)\, e^{\beta x}$$
  - $$h_0(t)$$ **left unspecified**
- Checking modelling assumptions esp. **proportional hazards**

#### Roadmap 🗾

1.  **Parametric** models: choose a shape for $$h_0(t)$$
2.  **Accelerated Failure Time (AFT)** models: effects on *time*, not on
    hazard

</div>

## Part A: Accelerated Failure Time (AFT) models

### The AFT idea

Before, we modelled the hazard, $$h(t \mid X)$$: the instantaneous rate
of an event happening at time $$t$$, given that the subject has survived
up to $$t$$, conditional on some covariates of interest $$X$$. We also
posed the following question (but didn’t explore it):

*What happens if proportionality fails?*

We listed three options: stratify, let the effect change over time
(e.g. with `tt()`), or step outside the Cox framework. Today we zoom in
on the third option. In this “accelerated time” framework, rather than
modelling a hazard we instead model the waiting time itself: the time
$$T$$ from study entry to the event.

$$\log T = \beta_0 + \beta X + \sigma\,\varepsilon$$

We model $$\log T$$ as a linear combination of:

- $$\beta_0$$: the log of a typical waiting time for a patient with
  $$X = 0$$
- $$\beta X$$: how the covariates shift that (log) waiting time
- $$\sigma\,\varepsilon$$: the spread of waiting times around it. The
  distribution of $$\varepsilon$$ decides which model we have (Weibull,
  log-normal, log-logistic), which is the subject of Part B.

### Time ratios (TRs)

Because we no longer model the hazard, we read the output of an AFT
model differently. Each exponentiated coefficient, $$e^{\beta}$$, is a
**time ratio** (TR). Let $$t_p$$ be the time by which a fraction $$p$$
of patients have relapsed (e.g. $$p = 0.5$$ gives the median). For a
categorical covariate, such as maintenance vs. placebo in our simulated
dataset:

$$
\text{TR} = \frac{t_p(\text{maintenance})}{t_p(\text{placebo})} = e^{\beta}
$$

the ratio of the time to relapse for someone on maintenance rather than
placebo. For a numeric covariate $$x_j$$:

$$
\text{TR} = \frac{t_p(x_j + 1)}{t_p(x_j)} = e^{\beta_j}
$$

the ratio of the time to relapse per one-unit increase in $$x_j$$: per
10 years for `I(age / 10)`, per doubling for `log2(biomarker)`.

In both cases:

- the same TR applies at **every** $$p$$ (e.g., the 50th or 10th
  percentile)
- other covariates are held fixed, so the TR is **adjusted** for them
- $$\text{TR} > 1$$: longer time to relapse; $$\text{TR} < 1$$: shorter;
  $$\text{TR} = 1$$: no effect

### PH vs. AFT

|  | Proportional hazards (Cox) | Accelerated failure time |
|----|----|----|
| Covariate acts on | the hazard (risk at each instant) | the time scale |
| Effect measure | hazard ratio | time ratio |
| “No effect” | HR = 1 | TR = 1 |
| “Beneficial” treatment | HR \< 1 | TR \> 1 |
| Baseline | unspecified | set by error distribution ($$\epsilon$$) |
| Key assumption | HR constant over time | TR constant across percentiles |

### Fitting an AFT model using `survival`

Below we will fit a parametric survival model using the `survreg` call
from the `survival` package. As per usual, the models syntax stays the
same. The main difference (other than the model call itself) is that now
we have to specify a model for the error structure (remember the
$$\sigma \varepsilon$$ from above) that our log time will inherit.

``` r
weib_fit  <- survreg(Surv(time, status) ~ group + I(age / 10) +
                         sex + stage + log2(biomarker),
                       data = analysis_pos, dist = "weibull")

summary(weib_fit)
```

    ## 
    ## Call:
    ## survreg(formula = Surv(time, status) ~ group + I(age/10) + sex + 
    ##     stage + log2(biomarker), data = analysis_pos, dist = "weibull")
    ##                    Value Std. Error     z       p
    ## (Intercept)       5.0217     0.2920 17.20 < 2e-16
    ## groupmaintenance  0.4645     0.0885  5.25 1.6e-07
    ## I(age/10)        -0.0550     0.0417 -1.32  0.1875
    ## sexMale          -0.1781     0.0850 -2.10  0.0361
    ## stageII          -0.2316     0.0948 -2.44  0.0145
    ## stageIII         -0.5799     0.1272 -4.56 5.1e-06
    ## log2(biomarker)  -0.1672     0.0512 -3.27  0.0011
    ## Log(scale)       -0.4990     0.0574 -8.69 < 2e-16
    ## 
    ## Scale= 0.607 
    ## 
    ## Weibull distribution
    ## Loglik(model)= -1128.6   Loglik(intercept only)= -1160.1
    ##  Chisq= 62.95 on 6 degrees of freedom, p= 1.1e-11 
    ## Number of Newton-Raphson Iterations: 7 
    ## n= 513

#### A word on the Weibull distribution

Throughout, we will assume that each patient’s time to relapse $$T$$
follows a Weibull distribution (equivalently, that $$\varepsilon$$ in
our AFT model follows an extreme-value distribution). There are other
options (see the aside below), but we will stick with this one to keep
today’s talk simple. For those less familiar with it: the Weibull is a
continuous distribution for positive waiting times, defined by a
**shape** $$k$$ and a **scale** $$\lambda$$. The scale stretches the
distribution along the time axis, and is where the covariates act
($$\lambda = e^{\beta_0 + \beta x}$$). The shape sets its form, and is
the same for every patient ($$k = 1/\sigma$$):

- $$k < 1$$: most relapses very early, with a long tail of late ones
- $$k = 1$$: the exponential
- $$k > 1$$: relapses cluster around a typical time; the larger $$k$$,
  the tighter

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
# one patient profile: placebo, 60, female, stage II, median biomarker
profile <- data.frame(group     = factor("placebo", levels = levels(analysis_pos$group)),
                      age       = 60,
                      sex       = "Female",
                      stage     = factor("II", levels = levels(analysis_pos$stage)),
                      biomarker = median(analysis_pos$biomarker))

our_shape <- round(1 / weib_fit$scale, 2)                                # k = 1 / sigma
our_scale <- exp(predict(weib_fit, newdata = profile, type = "lp"))      # lambda for this patient

t      <- seq(0.5, 2.5 * our_scale, length.out = 400)
shapes <- c(0.7, 1, our_shape, 3)

weib_dat <- bind_rows(lapply(shapes, \(k)
  data.frame(t, f = dweibull(t, shape = k, scale = our_scale),
             shape = ifelse(k == our_shape, paste0(k, " (our fit)"), as.character(k)))))

ggplot(weib_dat, aes(t, f, colour = shape)) +
  geom_line(linewidth = 1) +
  coord_cartesian(ylim = c(0, 1.5 * max(weib_dat$f[weib_dat$shape != "0.7"]))) +
  labs(x = "Months since entry", y = "Density of T", colour = "Shape k",
       title = "Weibull scale gives different shapes",
       subtitle = "Scale set to our fitted model's value for one placebo patient") +
  theme(legend.position = "bottom")
```

</details>

![](ws5-parametric-and-accelerated-failure-time-models_files/figure-gfm/weibull%20shapes-1.png)<!-- -->

<!-- Aside for other distributional options -->

<details class="aside-box" markdown="1">
<summary class="aside-box-title">Other common distributions, and how the Weibull compares</summary>

| Distribution | $$\varepsilon$$ (on $$\log T$$) | What $$T$$ looks like | `dist =` |
|----|----|----|----|
| Exponential | extreme value, $$\sigma = 1$$ | most relapses early; most spread out | `"exponential"` |
| Weibull | extreme value | spread set by $$\sigma$$ | `"weibull"` |
| Log-normal | normal | skewed, long right tail | `"lognormal"` |
| Log-logistic | logistic | like log-normal, heavier tail | `"loglogistic"` |

More shapes (gamma, splines) are in the `flexsurv` package.

``` r
dists <- c("exponential", "weibull", "lognormal", "loglogistic")

fits <- lapply(setNames(dists, dists), \(d)
  survreg(full_mod, data = analysis_pos, dist = d))

aic_tab <- data.frame(
  distribution = dists,
  logLik = sapply(fits, \(f) as.numeric(logLik(f))),
  df     = sapply(fits, \(f) attr(logLik(f), "df")),
  AIC    = sapply(fits, AIC),
  row.names = NULL
) |> arrange(AIC) |> mutate(dAIC = AIC - min(AIC))

knitr::kable(aic_tab, digits = 1)
```

| distribution |  logLik |  df |    AIC | dAIC |
|:-------------|--------:|----:|-------:|-----:|
| loglogistic  | -1123.9 |   8 | 2263.8 |  0.0 |
| weibull      | -1128.6 |   8 | 2273.2 |  9.4 |
| lognormal    | -1134.8 |   8 | 2285.5 | 21.7 |
| exponential  | -1159.0 |   7 | 2331.9 | 68.1 |

Lower AIC is a better trade-off between fit and complexity. Differences
under about 2 aren’t meaningful. AIC only ranks the candidates you gave
it.

``` r
p <- seq(0.01, 0.99, by = 0.01)

pred_curves <- function(fit, label) {
  q <- predict(fit, newdata = nd, type = "quantile", p = p)   # rows = groups
  data.frame(strata = rep(as.character(nd$group), times = length(p)),
             time   = as.vector(q),
             surv   = rep(1 - p, each = nrow(nd)),
             model  = label)
}

par_curves <- bind_rows(Map(pred_curves, fits, names(fits))) |>
  filter(time <= max(analysis_pos$time))

ggplot() +
  geom_step(data = km_df(km_group), aes(time, surv, colour = strata), linewidth = 0.8, alpha = 0.6) +
  geom_line(data = par_curves, aes(time, surv, colour = strata), linewidth = 1, linetype = "dashed") +
  facet_wrap(~ model, nrow = 1) +
  labs(x = "Months since entry", y = "Relapse-free probability", colour = NULL,
       title = "Kaplan-Meier (solid) vs. each fitted distribution (dashed)") +
  theme(legend.position = "bottom")
```

![](ws5-parametric-and-accelerated-failure-time-models_files/figure-gfm/KM%20vs%20all%20distributions-1.png)<!-- -->

</details>

### Writing it up

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
TR_gp <- round(exp(coef(weib_fit)[["groupmaintenance"]]), 2)
TR_gp_lcb  <- round(exp(confint(weib_fit)[2,1]), 2)   # extract LCB
TR_gp_ucb  <- round(exp(confint(weib_fit)[2,2]), 2)   # extract UCB
```

</details>

> Under a Weibull AFT model, time to relapse was longer on maintenance
> therapy than placebo (time ratio 1.59, 95% CI 1.34 – 1.89), adjusted
> for age, sex, stage and biomarker.

Tips:

- report TR and CI
- name the chosen **distribution** and why you chose it
- Say what it’s adjusted for
- State the reference group
- “1.5 times longer” applies to the **whole distribution** of times
  (e.g., 50th and 10th percentile)

### Predicted medians

``` r
med <- predict(weib_fit, newdata = nd, type = "quantile", p = 0.5)

data.frame(group = nd$group, median_months = round(med, 1)) |> knitr::kable()
```

| group       | median_months |
|:------------|--------------:|
| placebo     |          49.7 |
| maintenance |          79.1 |

``` r
round(med[2] / med[1], 2)   # ratio of medians = the time ratio for maintenance
```

    ##    2 
    ## 1.59

- Predicted times are what clinicians and patients ask for
- For the **same patient**, the ratio of the two medians **is** the time
  ratio

## Checking Assumptions

### Checking the distribution: linearized plots

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
base <- km_df(km_group) |>
  filter(time > 0, surv > 0, surv < 1) |>
  mutate(log_time = log(time))

lin <- bind_rows(
  transmute(base, strata, log_time, y = log(-log(surv)),  check = "Weibull: log(-log S)")
)

ggplot(lin, aes(log_time, y, colour = strata)) +
  geom_step(linewidth = 0.8) +
  facet_wrap(~ check, scales = "free_y") +
  labs(x = "log(months since entry)", y = NULL, colour = NULL,
       title = "Straight = distribution fits; parallel = common shape across groups") +
  theme(legend.position = "bottom")
```

</details>

![](ws5-parametric-and-accelerated-failure-time-models_files/figure-gfm/linearized%20KM%20plots-1.png)<!-- -->

### Checking the AFT assumption: is the ‘stretch’ the same throughout?

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
# here we use Kaplan-Meier to estimate the per-group time-to-event ratio
# for each percentile of waiting times 

km_arms <- survfit(group_mod, data = analysis_pos)   # one KM curve per arm

probs <- seq(0.1, 0.9, by = 0.1) # get percentiles by 0.1
qs    <- quantile(km_arms, probs = probs)$quantile   # rows: placebo, maintenance

ratios <- data.frame(p       = probs,
                     placebo = qs["group=placebo", ], 
                     maint   = qs["group=maintenance", ]) |>
  filter(!is.na(placebo), !is.na(maint)) |>          # percentiles both arms reach
  mutate(ratio = maint / placebo)

# bootstrap: resample patients within each arm, recompute the percentile ratios
set.seed(2026)
boot <- replicate(500, {
  d <- analysis_pos |> group_by(group) |> slice_sample(prop = 1, replace = TRUE) |> ungroup()
  q <- quantile(survfit(group_mod, data = d), probs = ratios$p)$quantile
  q[2, ] / q[1, ]
})

ratios <- ratios |>
  mutate(lo = apply(boot, 1, quantile, 0.025, na.rm = TRUE),
         hi = apply(boot, 1, quantile, 0.975, na.rm = TRUE))

tr_fit <- exp(coef(weib_fit)[["groupmaintenance"]])  # fitted (adjusted) time ratio
col    <- "#b03060"

ggplot(ratios, aes(100 * p, ratio)) +
  geom_hline(yintercept = 1, linetype = "dashed", colour = "grey50") +
  geom_hline(yintercept = tr_fit, linetype = "dotted", colour = col) +
  geom_errorbar(aes(ymin = lo, ymax = hi), width = 2, colour = col, alpha = 0.5) +
  geom_point(colour = col, size = 3) +
  annotate("text", x = max(100 * ratios$p), y = tr_fit,
           label = paste0("fitted TR = ", round(tr_fit, 2)),
           vjust = -0.6, hjust = 1.1, size = 3.5, colour = col) +
  annotate("text", x = max(100 * ratios$p), y = 1, label = "no effect",
           vjust = -0.6, hjust = 1, size = 3.5, colour = "grey40") +
  scale_x_continuous(breaks = 100 * ratios$p,
                     labels = paste0(100 * ratios$p, "th")) +
  scale_y_log10() +
  expand_limits(y = c(0.9, max(ratios$hi, na.rm = TRUE) * 1.05)) +
  labs(x = "Percentile (share of patients relapsed)",
       y = "Maintenance time / placebo time (log scale)",
       title = "Is this ratio the same at every percentile?",
       subtitle = "Bars: 95% bootstrap intervals (500 resamples within arm)")
```

</details>

![](ws5-parametric-and-accelerated-failure-time-models_files/figure-gfm/percentile%20ratio%20plot-1.png)<!-- -->

Takeaway:

- Each point says how much longer maintenance took to reach the same
  share relapsed
- AFT tells us that there should be a single time ratio at every
  percentile (i.e., a flat line)
- Points **above 1**: maintenance delays relapse

### Does each arm need its own shape?

<details class="code-nonessential" markdown="1"><summary>Show code (optional)</summary>

``` r
# fit the same model, but update it to include the per-group strata term
# so that each group (maintenance, placebo) gets a fit with its own shape 
# parameter
weib_strat <- survreg(update(full_mod, . ~ . + strata(group)),
                      data = analysis_pos, dist = "weibull")
# calculate the log-liklihood for the two fits (and log-likelihood ratio)
lr <- -2 * (logLik(weib_fit) - logLik(weib_strat))
# calculate the df used for the larger model
df <- attr(logLik(weib_strat), "df") - attr(logLik(weib_fit), "df")
# calculate the p-value using a chisq test
p  <- pchisq(as.numeric(lr), df = df, lower.tail = FALSE)
c(LR = as.numeric(lr), df = df, p = p)
```

</details>

    ##         LR         df          p 
    ## 5.61669312 1.00000000 0.01779019

Above the likelihood ratio test tells us that there is some evidence
that the AFT condition (constant TR across percentiles) may be violated
(though the evidence is not particularly strong). We will just note that
this is just one way to determine the appropriateness of the AFT and
move on without further diagnostics.

### Overall fit: Cox–Snell residuals

As in the previous lesson, we can ask not only how well our we meet the
model assumptions, but also how well our model **fits** the data.
Similar to the Cox- PH model, we cannot rely on more ‘standard’
residuals. Instead, we can use a Cox-Snell residual.

``` r
# Weibull: H(t | x) = (t / exp(lp))^(1 / scale)
# lp returns the per-patient linear predictor 
lp <- predict(weib_fit, type = "lp")

# log(analysis_pos$time/exp(lp)^(1/sigma)) = (log(analysis_pos$time) - lp)/sigma
cs <- (analysis_pos$time / exp(lp))^(1 / weib_fit$scale)
# get residuals as plottable df
cs_km <- km_df(survfit(Surv(cs, analysis_pos$status) ~ 1)) |> filter(surv > 0)

ggplot(cs_km, aes(time, -log(surv))) +
  geom_step(linewidth = 1) +
  geom_abline(intercept = 0, slope = 1, linetype = "dashed") +
  labs(x = "Cox-Snell residual", y = "−log S(residual), from KM")
```

![](ws5-parametric-and-accelerated-failure-time-models_files/figure-gfm/cox-snell%20residuals-1.png)<!-- -->

If our model is correct, we should see the Cox-Snell residuals closely
follow the 1:1 line. For much of our line this is the case, however, as
more and more patients leave the study (due to relapse or drop-out) we
get a worse estimate of the true survival curve.

### Other residuals

``` r
dev <- residuals(weib_fit, type = "deviance")

ggplot(data.frame(lp, dev), aes(lp, dev)) +
  geom_jitter(width = 0.02, alpha = 0.4) +
  geom_hline(yintercept = c(-2, 2), linetype = "dashed") +
  labs(x = "Linear predictor (log time scale)", y = "Deviance residual")
```

![](ws5-parametric-and-accelerated-failure-time-models_files/figure-gfm/survreg%20deviance%20residuals-1.png)<!-- -->

- Same reading as Part 4: look for outliers, not a pattern
- `residuals(fit, type = "dfbeta")` works for `survreg` too

## Part C: Conclusions

### Why make an assumption about the baseline?

- The Cox model never estimates $$h_0(t)$$; that’s what makes it robust
- Choosing a distribution gives you:
  - a **smooth** survival curve and hazard
  - **predicted times**: medians, percentiles
  - because our model is parametric we can **extrapolate** past the end
    of follow-up
  - more precise estimates, *if* the shape is right

### Cox or AFT?

- **Cox**: you want an HR and don’t need the baseline; PH holds
- **AFT**: PH fails, or you want **time** effects and predicted times
- If no simple shape fits: flexible parametric (spline) models in
  `flexsurv`

### Summary

- Parametric models choose a shape for the baseline: smooth curves,
  predicted times, extrapolation
- `survreg()` fits **AFT** models: coefficients act on **log time**
- **Time ratio** $$e^{\beta}$$ \> 1 = longer time to event; HR \< 1 =
  lower hazard
- Choose the distribution with AIC **and** plots: KM overlay, Q–Q,
  Cox–Snell
- Be explicit when a prediction relies on extrapolation

### References

Columbia University: Time-To-Event Data Analysis

Ho, Nhan T. Introduction to Bio-Medical data analysis with R.
<https://bookdown.org/nhanhocumc/biodata-r/>. 2025.

Wei, L. J. (1992). The accelerated failure time model: a useful
alternative to the Cox regression model in survival analysis.
*Statistics in Medicine*, 11(14–15), 1871–1879.

Collett, D. (2015). *Modelling Survival Data in Medical Research* (3rd
ed.). Chapman & Hall/CRC.

Kleinbaum, D. G., & Klein, M. (2012). *Survival Analysis: A
Self-Learning Text* (3rd ed.). Springer.

Jackson, C. (2016). flexsurv: A platform for parametric survival
modeling in R. *Journal of Statistical Software*, 70(8), 1–33.

[040. Accelerated Failure Time
Models](https://www.youtube.com/watch?v=eCYHvWvNqTc&t=568s)

Therneau, T. M., & Grambsch, P. M. (2000). *Modeling Survival Data:
Extending the Cox Model*. Springer.

Christopher Jackson (2016). flexsurv: A Platform for Parametric Survival
Modeling in R. Journal of Statistical Software, 70(8), 1-33.
<doi:10.18637/jss.v070.i08>
