---
title: "GLMs and GAMs in R (Part 3): Intro to Generalized Additive Models"
output:
  html_document:
    keep_md: yes
---

<script>
  MathJax = {
    tex: { inlineMath: [['$','$'], ['\\(','\\)']],
           displayMath: [['$$','$$'], ['\\[','\\]']] },
    svg: { fontCache: 'global' }
  };
</script>
<script src="https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-svg.js" id="MathJax-script" async></script>

<style>
  .site-footer,
  .footer { display: none; }

  html { scroll-behavior: smooth; }

  .ws-page {
    display: flex;
    gap: 34px;
    align-items: flex-start;
    max-width: 1150px;
    margin: 0 auto;
  }

  .ws-toc {
    position: sticky;
    top: 20px;
    flex: 0 0 225px;
    max-height: calc(100vh - 40px);
    overflow-y: auto;
    font-size: 0.88rem;
  }
  .ws-toc-title {
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    font-size: 0.74rem;
    color: #888;
    padding: 0 10px 8px;
  }
  .ws-toc nav ul { list-style: none; margin: 0; padding: 0; }
  .ws-toc nav a {
    display: block;
    padding: 5px 10px;
    color: #333;
    text-decoration: none;
    border-left: 2px solid transparent;
    line-height: 1.3;
  }
  .ws-toc nav a:hover {
    border-left-color: #666;
    background: rgba(0, 0, 0, 0.04);
    color: #000;
  }
  .ws-toc nav a.active {
    border-left-color: #EE6677;
    color: #000;
    font-weight: 600;
  }
  .ws-toc nav li.sub a {
    padding-left: 24px;
    font-size: 0.83rem;
    color: #666;
  }

  .ws-body { flex: 1 1 auto; min-width: 0; }
  .ws-body h1, .ws-body h2 { scroll-margin-top: 16px; }

  @media (max-width: 900px) {
    .ws-page { flex-direction: column; gap: 12px; }
    .ws-toc {
      position: static;
      flex-basis: auto;
      width: 100%;
      max-height: none;
      border-bottom: 1px solid #ddd;
      padding-bottom: 10px;
      margin-bottom: 6px;
    }
  }
</style>

# GLMs and GAMs in R (Part 3): Intro to Generalized Additive Models

<div class="ws-page">

  <aside class="ws-toc">
    <div class="ws-toc-title">On this page</div>
    <nav>
      <ul>
        <li><a href="#what-you-will-learn">What You Will Learn</a></li>
        <li><a href="#setup">Setup</a></li>
        <li><a href="#part-a">A. What a Smooth Is</a></li>
        <li class="sub"><a href="#simulated">A known answer</a></li>
        <li class="sub"><a href="#basis">A sum of basis functions</a></li>
        <li class="sub"><a href="#unpenalized">Picking the flexibility yourself</a></li>
        <li class="sub"><a href="#penalty">The penalty</a></li>
        <li class="sub"><a href="#k-and-lambda">k against lambda</a></li>
        <li><a href="#part-b">B. Fitting GAMs on Real Data</a></li>
        <li class="sub"><a href="#fitting">Fitting</a></li>
        <li class="sub"><a href="#reading-summary">Reading the summary</a></li>
        <li class="sub"><a href="#smooth-shapes">What the smooths look like</a></li>
        <li class="sub"><a href="#comparing-depth">Linear, quadratic, smooth</a></li>
        <li class="sub"><a href="#basis-choice">Does the basis matter?</a></li>
        <li class="sub"><a href="#intercept">Where the intercept went</a></li>
        <li><a href="#part-c">C. Does It Need to Be Smooth?</a></li>
        <li class="sub"><a href="#edf">Reading the edf</a></li>
        <li class="sub"><a href="#shrinkage">Letting the model drop a term</a></li>
        <li class="sub"><a href="#gam-check">gam.check and the k-index</a></li>
        <li class="sub"><a href="#concurvity">Concurvity</a></li>
        <li class="sub"><a href="#limits">What a GAM does not give you</a></li>
        <li><a href="#you-try">YOU TRY!</a></li>
        <li><a href="#summary">So... what did we learn?</a></li>
        <li><a href="#next-time">Next Time</a></li>
        <li><a href="#references">References</a></li>
      </ul>
    </nav>
  </aside>

  <div class="ws-body" markdown="1">

> Last time, the earthquake model said the effect of depth was a straight line on the log scale, the residuals said otherwise, and the only fix on offer was a squared term, which means guessing the shape before you fit it. Today we stop guessing. A smooth term is built from a set of simple functions added together, and a penalty decides how much the result is allowed to bend. You choose neither the shape nor the flexibility. You choose a ceiling, and the data does the rest.

## What You Will Learn {#what-you-will-learn}

By the end of this session you will be able to:

1. Write a GAM, and say which part of a GLM it replaces and which parts it keeps.
2. Build a smooth by hand out of basis functions, and see the fitted curve as their weighted sum.
3. Say what the penalty penalizes, and what the smoothing parameter trades against what.
4. Tell the two flexibility controls apart, where `k` sets a ceiling and $\lambda$ does the choosing.
5. Read effective degrees of freedom, and recognise the value that means "straight line".
6. Fit a GAM with `mgcv::gam()`, and read every block of `summary()` output.
7. Plot a smooth with its uncertainty, and compare linear, quadratic, and smooth versions of one predictor.
8. Use `gam.check()` and the k-index to tell a basis that is too small from a model that is wrong.
9. Check concurvity, which is what collinearity becomes once terms are curves.

## Setup {#setup}

`mgcv` and `splines` both ship with R, so `ggplot2` is the only install. We keep the earthquake data from Part 2 and add a simulation where the true curve is known.

```r
packages <- c("ggplot2")
toInstall <- packages[!(packages %in% installed.packages()[, "Package"])]
if (length(toInstall)) install.packages(toInstall)

library(ggplot2)
library(mgcv)          
library(splines)      
theme_set(theme_classic(base_size = 14))

dispersion <- function(model) {
  sum(residuals(model, type = "pearson")^2) / df.residual(model)
}
```

> If you took this series last year you will have `gratia` installed, which draws `mgcv` models with `ggplot2` through `draw()` and `appraise()`. Everything below is hand-built so that nothing is hidden, but `gratia::draw(model)` reproduces most of these figures in one line.

# Part A: What a Smooth Is {#part-a}

## A Known Answer {#simulated}

A GLM writes the linear predictor as a weighted sum of the predictors.

$$g(\mu_i) = \beta_0 + \beta_1 x_{i1} + \beta_2 x_{i2} + \cdots$$

A GAM replaces some of those terms with functions estimated from the data.

$$g(\mu_i) = \beta_0 + f_1(x_{i1}) + f_2(x_{i2}) + \cdots$$

Nothing else moves. The distribution is still chosen to match the response, the link still maps the mean onto an unbounded scale, and the terms are still added. Every GLM is a GAM whose functions happen to be straight lines, and every linear model is a GLM. The family gets wider as the series goes on, and nothing you learned in Parts 1 and 2 of this series is discarded.

To see what the flexibility buys us, let's start where the answer is known.

```r
trueFunction <- function(x) {
  0.2 * x^11 * (10 * (1 - x))^6 + 10 * (10 * x)^3 * (1 - x)^10
}

set.seed(2026)
nSim <- 200
simData <- data.frame(x = sort(runif(nSim)))
simData$truth <- trueFunction(simData$x)
simData$y <- simData$truth + rnorm(nSim, sd = 2)

gridX <- seq(0, 1, length.out = 400)
simGrid <- data.frame(x = gridX, truth = trueFunction(gridX))

round(c(observations = nSim, noiseSd = 2,
        signalRange = diff(range(simData$truth)),
        correlationWithX = cor(simData$x, simData$y)), 3)
```

```
    observations          noiseSd      signalRange correlationWithX 
         200.000            2.000            8.919           -0.399 
```

That function has a sharp peak early and a long shallow tail. Fit it three ways.

```r
linearFit    <- lm(y ~ x, data = simData)
quadraticFit <- lm(y ~ poly(x, 2, raw = TRUE), data = simData)
smoothFit    <- gam(y ~ s(x), data = simData, method = "REML")

threeTable <- data.frame(
  model = c("straight line", "quadratic", "smooth"),
  parameters = c(2, 3, sum(smoothFit$edf)),
  rSquared = c(summary(linearFit)$r.squared,
               summary(quadraticFit)$r.squared,
               summary(smoothFit)$r.sq),
  residualSd = c(summary(linearFit)$sigma, summary(quadraticFit)$sigma,
                 sqrt(smoothFit$sig2)),
  AIC = c(AIC(linearFit), AIC(quadraticFit), AIC(smoothFit)))
threeTable[, -1] <- round(threeTable[, -1], 3)
threeTable
```

```
          model parameters rSquared residualSd      AIC
1 straight line      2.000    0.159      3.054 1018.175
2     quadratic      3.000    0.344      2.704  970.494
3        smooth      8.566    0.683      1.870  828.669
```

![](../assets/images/gam-glm-series-plots/3-three-fits.png)

The straight line has one slope for a relationship that reverses. The quadratic can turn once and must do so symmetrically, so it has difficulty with the peak and misses the tail behaviour. 

Notice the second column of the table above. The smooth model did not cost a integer number of parameters. That number is the effective degrees of freedom, and we will come back to it shortly.

## A Sum of Basis Functions {#basis}

A smooth a weighted sum of simple fixed functions.

$$f(x) = \sum_{j=1}^{k} \gamma_j \, b_j(x)$$

where each $b_j$ is a basis function chosen in advance and each $\gamma_j$ is a coefficient estimated from the data. The functions are fixed and known before any fitting happens. Only the weights are estimated. That makes a smooth term a linear model in disguise, which is why everything from Part 2 of the series still applies.

Build one by hand to see this. `bs()` from the `splines` package returns a matrix whose columns are B-spline basis functions evaluated at your data.

```r
basisObject <- bs(simData$x, df = 8)
basisFit <- lm(simData$y ~ basisObject)

dim(basisObject)
round(coef(basisFit), 3)
```

```
> dim(basisObject)
[1] 200   8

> round(coef(basisFit), 3)
 (Intercept) basisObject1 basisObject2 basisObject3 basisObject4 basisObject5 basisObject6 basisObject7 basisObject8 
      -0.290       -0.747        9.390        9.958        2.012        4.709        2.145       -0.437        0.867 
```

![](../assets/images/gam-glm-series-plots/3-basis.png)

The left panel is the eight basis functions. Each is a bump that is nonzero over part of the range of `x` and flat everywhere else, which is what makes the fit local. The right panel is the same eight functions, each multiplied by its estimated coefficient, so some point up, some point down, and some are nearly flattened.

Add them up and you have the curve.

![](../assets/images/gam-glm-series-plots/3-basis-sum.png)

That is a smooth. No shape was specified. The eight weights were estimated by ordinary least squares, the same as any other linear model, and the curve is what their sum happens to look like.

## Picking the Flexibility Yourself {#unpenalized}

The basis above had eight columns because `df = 8` was know. Change that number and the fit changes.

```r
degreesOfFreedom <- c(4, 8, 20, 40)
round(do.call(rbind, lapply(degreesOfFreedom, function(d) {
  fit <- lm(y ~ bs(x, df = d), data = simData)
  prediction <- predict(fit, data.frame(x = gridX))
  data.frame(df = d, residualSd = summary(fit)$sigma, AIC = AIC(fit),
             meanSquaredErrorAgainstTruth =
               mean((prediction - simGrid$truth)^2))
})), 3)
```

```
  df residualSd     AIC meanSquaredErrorAgainstTruth
1  4      1.989 849.660                        0.736
2  8      1.859 826.482                        0.103
3 20      1.866 838.919                        0.305
4 40      1.865 854.900                        0.622
```

![](../assets/images/gam-glm-series-plots/3-df-choice.png)

Read the last column of that table against the panels below it. Four basis functions cannot reach the peak. Forty seems to overfit and captures a lot of the noise, and the error against the true function increases even though the residual standard deviation keeps falling.

So an unpenalized regression spline creating a new problem we need to consider. You no longer specify the shape, but you do specify the flexibility, and the fit is sensitive to that choice.

## The Penalty {#penalty}

The fix is to stop treating flexibility as a yes or no decision. Allow large bases, but penalize the model for making using too many of them.

Diving into a bit of theory, a "wiggly"" function has a large second derivative. A straight line has none. So integrate the squared second derivative over the range and add it to the quantity being minimized. For a Gaussian response,

$$\sum_{i=1}^{n}\left(y_i - \beta_0 - f(x_i)\right)^2 \; + \; \lambda \int f''(x)^2 \, dx$$

Since $f$ is a weighted sum of known functions, the integral is a quadratic form in the coefficients,

$$\int f''(x)^2 \, dx = \boldsymbol{\gamma}^{\top} \mathbf{S} \boldsymbol{\gamma}$$

where $\mathbf{S}$ is a fixed matrix computed from the basis before fitting. For any other family the residual sum of squares is replaced by the deviance, and the shape of the problem does not change.

$$-2\,\ell(\boldsymbol{\beta}) \; + \; \lambda \, \boldsymbol{\beta}^{\top} \mathbf{S} \boldsymbol{\beta}$$

$\lambda$ is the smoothing parameter and it does the work that `df` did, except on a continuum and chosen by the data rather than by you. At $\lambda = 0$ you have the unpenalized spline. As $\lambda$ grows the curve straightens. In the limit it becomes a straight line. The penalty cannot see a straight line, because a straight line has no second derivative, so an infinite penalty leaves the linear fit standing rather than deleting the term.

```r
penalizedFit <- gam(y ~ s(x, k = 20), data = simData, method = "REML")
spHat <- penalizedFit$sp

round(c(lambda = unname(spHat),
        smoothEdf = summary(penalizedFit)$s.table[1, "edf"],
        totalEdf = sum(penalizedFit$edf),
        residualSd = sqrt(penalizedFit$sig2)), 4)
```

```
    lambda  smoothEdf   totalEdf residualSd 
    0.0083     8.9931     9.9931     1.8640 
```

`method = "REML"` is how $\lambda$ was chosen. Restricted maximum likelihood treats the smooth as a random effect and estimates its variance, and in practice it is more stable than the generalized cross-validation that `mgcv` uses by default.

Let's fix $\lambda$ by hand at multiples of the chosen value.

```r
multipliers <- c(1/1000, 1/30, 1, 30, 1000)
round(do.call(rbind, lapply(multipliers, function(m) {
  fit <- gam(y ~ s(x, k = 20), data = simData, sp = spHat * m)
  prediction <- predict(fit, data.frame(x = gridX))
  data.frame(lambda = unname(spHat * m),
             smoothEdf = summary(fit)$s.table[1, "edf"],
             meanSquaredErrorAgainstTruth =
               mean((prediction - simGrid$truth)^2))
})), 4)
```

```
  lambda smoothEdf meanSquaredErrorAgainstTruth
1 0.0000   18.8956                       0.2744
2 0.0003   16.6039                       0.1925
3 0.0083    8.9931                       0.1259
4 0.2499    3.9449                       0.7667
5 8.3297    1.6654                       3.5209
```

![](../assets/images/gam-glm-series-plots/3-penalty.png)

One basis, five penalties, five fits that run from most to least flexible. The middle panel is the one REML picked without being told the truth.

Another view of the same information is looking at it as a "path"" rather than five snapshots.

```r
lambdaSequence <- spHat * 10^seq(-6, 6, length.out = 45)
lambdaPath <- do.call(rbind, lapply(lambdaSequence, function(L) {
  fit <- gam(y ~ s(x, k = 20), data = simData, sp = L, method = "REML")
  data.frame(lambda = L,
             edf = summary(fit)$s.table[1, "edf"],
             remlScore = fit$gcv.ubre)
}))
round(head(lambdaPath, 3), 4)
round(tail(lambdaPath, 3), 4)
```

```
> round(head(lambdaPath, 3), 4)
      lambda     edf remlScore
REML       0 18.9999  524.9101
REML1      0 18.9998  519.2584
REML2      0 18.9996  513.6068

> round(tail(lambdaPath, 3), 4)
         lambda    edf remlScore
REML42 2372.334 1.0041  507.2453
REML43 4445.321 1.0022  507.2801
REML44 8329.720 1.0012  507.2987
```

![](../assets/images/gam-glm-series-plots/3-lambda-path.png)

From the left panel, we see that effective degrees of freedom fall continuously from the basis dimension down toward 1 as the penalty grows. Flexibility is not a count of parameters; rather, it is a position on that curve, and $\lambda$ sets it.

Effective degrees of freedom are the trace of the matrix that maps the response onto the fitted values,

$$\text{edf} = \text{tr}\!\left[\left(\mathbf{X}^{\top}\mathbf{W}\mathbf{X} + \lambda \mathbf{S}\right)^{-1}\mathbf{X}^{\top}\mathbf{W}\mathbf{X}\right]$$

which is the generalization of counting parameters. An unpenalized model with $p$ coefficients has $p$ degrees of freedom. A penalized model has fewer, because the penalty has taken some of the freedom away. **A smooth term with an edf near 1 is a straight line.** Building on this, Part C decides whether a term needs to be smooth at all.

## k vs $\lambda$ {#k-and-lambda}

Two numbers control a smooth.

`k` is the basis dimension, which is the number of basis functions, and it sets the most flexibility. $\lambda$ is the smoothing parameter, which decides how much of that ceiling gets used.

So `k` only has to be large enough. Past that, raising it changes almost nothing, because the penalty absorbs the difference.

```r
basisSizes <- c(5, 10, 20, 40)
round(do.call(rbind, lapply(basisSizes, function(kk) {
  fit <- gam(y ~ s(x, k = kk), data = simData, method = "REML")
  prediction <- predict(fit, data.frame(x = gridX))
  data.frame(k = kk, smoothEdf = summary(fit)$s.table[1, "edf"],
             lambda = unname(fit$sp), AIC = AIC(fit),
             meanSquaredErrorAgainstTruth =
               mean((prediction - simGrid$truth)^2))
})), 4)
```

```
   k smoothEdf lambda      AIC meanSquaredErrorAgainstTruth
1  5    3.9686 0.0026 848.2179                       0.6625
2 10    7.5664 0.0083 828.6687                       0.1304
3 20    8.9931 0.0083 828.9583                       0.1259
4 40    9.1688 0.0707 829.1093                       0.1260
```

![](../assets/images/gam-glm-series-plots/3-k.png)

Compare this figure with the unpenalized one. There, `df = 40` was overfitting. Here, `k = 40` produces the same curve as `k = 20`, because $\lambda$ grew to compensate. The estimated edf settles at a value the data supports and stops.

A practical rule is to leave `k` at its default, check afterwards whether it was large enough, and raise it if needed. The check is in Part C.

# Part B: Fitting GAMs on Real Data {#part-b}

## Fitting {#fitting}

Swap `glm()` for `gam()` and wrap the terms you want to bend in `s()`. The family argument is unchanged.

```r
data(quakes)

quakeLinear    <- gam(stations ~ mag + depth, family = poisson(link = "log"),
                      data = quakes, method = "REML")
quakeQuadratic <- gam(stations ~ mag + depth + I(depth^2),
                      family = poisson(link = "log"), data = quakes,
                      method = "REML")
quakeSmooth    <- gam(stations ~ s(mag) + s(depth),
                      family = poisson(link = "log"), data = quakes,
                      method = "REML")
```

All three are GAMs. The first two have no smooths in them, which is allowed and is sometimes the right choice. Fitting them through `gam()` rather than `glm()` means `anova()` and `AIC()` compare them without erroring in R.

## Reading the Summary {#reading-summary}

```r
summary(quakeSmooth)
```

```
Family: poisson 
Link function: log 

Formula:
stations ~ s(mag) + s(depth)

Parametric coefficients:
            Estimate Std. Error z value Pr(>|z|)    
(Intercept) 3.376645   0.006158   548.3   <2e-16 ***
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

Approximate significance of smooth terms:
           edf Ref.df Chi.sq p-value    
s(mag)   6.611  7.707 9879.3  <2e-16 ***
s(depth) 7.853  8.654  199.3  <2e-16 ***
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

R-sq.(adj) =  0.801   Deviance explained = 78.7%
-REML = 3927.1  Scale est. = 1         n = 1000
```

The output is a little different than we have seen before, so let's dive into each part to see what question they answer.

**Parametric coefficients.** The intercept, and any term not wrapped in `s()`. These read as they did in Parts 1 and 2 of this series, on the link scale.

**Approximate significance of smooth terms.** One row per smooth, and four columns. `edf` is the effective degrees of freedom, so it says how much the curve bent. `Ref.df` is a reference value used to build the test. The test statistic is a chi-square for a Poisson or binomial fit and an F for a Gaussian one. The p-value tests whether the whole smooth is flat, so it answers our usual question of if the the predictor is statistically significant in the model, not "is this curve the right shape".

The word **approximate** is in that heading for a reason. The smoothing parameter was estimated from the same data, and the test does not fully account for that. Treat these p-values as a guide and not as a decision rule.

**R-sq.(adj) and Deviance explained.** Two summaries of fit. For a non-Gaussian family, deviance explained is the one we would typically report.

**REML score and Scale est.** The value of the criterion that chose the smoothing parameters, and the estimated scale. For a Poisson the scale is fixed at 1.

## Linear, Quadratic, Smooth {#comparing-depth}

```r
depthTable <- data.frame(
  model = c("linear", "quadratic", "smooth"),
  totalEdf = c(sum(quakeLinear$edf), sum(quakeQuadratic$edf),
               sum(quakeSmooth$edf)),
  deviance = c(deviance(quakeLinear), deviance(quakeQuadratic),
               deviance(quakeSmooth)),
  devianceExplained = c(summary(quakeLinear)$dev.expl,
                        summary(quakeQuadratic)$dev.expl,
                        summary(quakeSmooth)$dev.expl),
  AIC = c(AIC(quakeLinear), AIC(quakeQuadratic), AIC(quakeSmooth)),
  dispersion = c(dispersion(quakeLinear), dispersion(quakeQuadratic),
                 dispersion(quakeSmooth)))
depthTable[, -1] <- round(depthTable[, -1], 4)
depthTable
```

```
      model totalEdf deviance devianceExplained      AIC dispersion
1    linear   3.0000 2870.621            0.7647 8052.749     2.8736
2 quadratic   4.0000 2857.732            0.7657 8041.860     2.8671
3    smooth  15.4638 2597.776            0.7870 7807.571     2.6529
```

```r
anova(quakeLinear, quakeSmooth, test = "Chisq")
```

```
Analysis of Deviance Table
Model 1: stations ~ mag + depth
Model 2: stations ~ s(mag) + s(depth)
  Resid. Df Resid. Dev    Df Deviance  Pr(>Chi)    
1    997.00     2870.6                             
2    981.27     2597.8 15.73   272.85 < 2.2e-16 ***
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1
```

Part 2 of this series left this model with a dispersion of 2.874 and we called that overdispersion. Part 2 also warned that a shape problem shows up disguised as an overdispersion problem, because a model with the wrong shape has residuals that are too large, and the dispersion statistic cannot tell you why. Compare the dispersion across the three rows. Whatever the smooth absorbed was not necessarily extra variance. It was a bend the linear model could not follow.

Check the shape before reaching for a quasi-Poisson or a negative binomial. Fixing the variance model when the mean model is incorrectly specified may hide the problem behind a wider interval.

![](../assets/images/gam-glm-series-plots/3-quakes-compare.png)

## What the Smooths Look Like {#smooth-shapes}

A coefficient can be printed. A curve has to be plotted. `type = "terms"` returns each term's own contribution to the linear predictor, which is what a partial effect plot shows.

```r
partialEffect <- function(model, variable, data) {
  grid <- data.frame(mag = median(data$mag), depth = median(data$depth))
  grid <- grid[rep(1, 200), ]
  grid[[variable]] <- seq(min(data[[variable]]), max(data[[variable]]),
                          length.out = 200)
  terms <- predict(model, grid, type = "terms", se.fit = TRUE)
  column <- paste0("s(", variable, ")")
  data.frame(x = grid[[variable]],
             fit = terms$fit[, column],
             lower = terms$fit[, column] - 1.96 * terms$se.fit[, column],
             upper = terms$fit[, column] + 1.96 * terms$se.fit[, column],
             panel = paste0("s(", variable, ")"))
}

smoothShapes <- rbind(partialEffect(quakeSmooth, "mag", quakes),
                      partialEffect(quakeSmooth, "depth", quakes))
smoothShapes[c(1, 100, 200, 201, 300, 400), ]
```

```
               x          fit      lower       upper    panel
1        4.00000 -0.731067705 -0.7874377 -0.67469768   s(mag)
1.99     5.19397  0.773384520  0.7476999  0.79906917   s(mag)
1.199    6.40000  1.448341618  1.2887413  1.60794196   s(mag)
11      40.00000 -0.156214464 -0.1880806 -0.12434836 s(depth)
1.991  358.39196  0.007924624 -0.0422812  0.05813045 s(depth)
1.1991 680.00000  0.256751411  0.1506646  0.36283823 s(depth)
```

![](../assets/images/gam-glm-series-plots/3-quakes-smooths.png)

Three things about reading these panels.

The y-axis is a contribution to the linear predictor, so it is on the log scale here and it is centred at zero. A value of 0.5 means that depth pushes the expected count up by a factor of $e^{0.5}$ relative to an average earthquake.

The band is the same link-scale interval from Parts 1 and 2 of the series, transformed at the end rather than at the start. It widens where the data thin out.

## Does the Basis Matter? {#basis-choice}

`s()` defaults to a thin plate regression spline. Two other common choices are a cubic regression spline and a P-spline.

| `bs =` | Basis | Notes |
|---|---|---|
| `"tp"` | Thin plate regression spline | The default. No knot placement to worry about, works in any number of dimensions, slightly slower to set up. |
| `"cr"` | Cubic regression spline | Knots spread through the data. Fast, and the usual choice for large datasets. |
| `"ps"` | P-spline | B-spline basis with a difference penalty. The construction from Part A, penalized. |
| `"re"` | Random effect | Not a curve. A random intercept, which is Part 6. |
| `"cc"` | Cyclic cubic spline | Ends are tied together, for angles and time of year. |

```r
bases <- c("tp", "cr", "ps")
basisTable <- do.call(rbind, lapply(bases, function(b) {
  fit <- gam(stations ~ s(mag, bs = b) + s(depth, bs = b),
             family = poisson(link = "log"), data = quakes, method = "REML")
  data.frame(basis = b, magEdf = summary(fit)$s.table[1, "edf"],
             depthEdf = summary(fit)$s.table[2, "edf"],
             AIC = AIC(fit), deviance = deviance(fit))
}))
basisTable[, -1] <- round(basisTable[, -1], 4)
basisTable
```

```
  basis magEdf depthEdf      AIC deviance
1    tp 6.6112   7.8526 7807.571 2597.776
2    cr 6.7501   7.9349 7804.784 2594.590
3    ps 5.8135   6.5952 7814.745 2608.769
```

![](../assets/images/gam-glm-series-plots/3-bases.png)

Three bases, three separate fits, and one visible curve. The penalty is doing most of the work. Choose `"cr"` when the dataset is large enough that speed matters, `"cc"` when the variable wraps around, and otherwise you can try leaving the default as is.

## Sidenote: Where the Intercept Went {#intercept}

A basis of $k$ functions can reproduce a constant, and so can the intercept, so the model as written has two ways to say the same thing. `mgcv` removes the ambiguity by constraining every smooth to sum to zero over the observed data.

$$\sum_{i=1}^{n} \hat{f}(x_i) = 0$$

```r
round(c(linearIntercept = unname(coef(quakeLinear)[1]),
        smoothIntercept = unname(coef(quakeSmooth)[1]),
        expSmoothIntercept = exp(unname(coef(quakeSmooth)[1])),
        meanStations = mean(quakes$stations)), 4)
round(c(sumOfSmoothAtData =
          sum(predict(quakeSmooth, type = "terms")[, "s(depth)"])), 6)
```

```
   linearIntercept    smoothIntercept expSmoothIntercept       meanStations 
           -2.2048             3.3766            29.2724            33.4180 

> round(c(sumOfSmoothAtData =
+           sum(predict(quakeSmooth, type = "terms")[, "s(depth)"])), 6)
sumOfSmoothAtData 
                0 
```

That constraint changes what the intercept means. In the linear model it was the log expected count at a magnitude of zero and a depth of zero, which is an earthquake that does not exist. In the GAM every smooth contributes nothing on average, so the intercept is the log expected count for an average earthquake.

**Do not compare intercepts across models with different smooth specifications.** They are answering different questions. This was the same trap as `raceblack` in Part 1, where a coefficient only means something once you know what it is being measured against.

# Part C: Does It Need to Be Smooth? {#part-c}

## Reading the edf {#edf}

The decision does not need a new tool. 

```r
round(summary(quakeSmooth)$s.table, 4)
```

```
            edf Ref.df    Chi.sq p-value
s(mag)   6.6112 7.7070 9879.2986       0
s(depth) 7.8526 8.6535  199.3405       0
```

An edf near 1 says the penalty flattened that term to a straight line on its own. The model has told you the term does not need to be smooth, and you can refit it as a parametric term for a simpler model that fits the same.

An edf well above 1 says the curve might be the right choice. Between about 1 and 2 the curve is gently bent. Above 5 or 6 there are several turns in it, and you should ask whether they are real or whether the data are thin in that region.

```r
heavilyPenalized <- gam(stations ~ s(mag) + s(depth),
                        family = poisson(link = "log"), data = quakes,
                        sp = c(1e8, 1e8))

round(c(magEdfEstimated = summary(quakeSmooth)$s.table[1, "edf"],
        depthEdfEstimated = summary(quakeSmooth)$s.table[2, "edf"],
        magEdfPenalized = summary(heavilyPenalized)$s.table[1, "edf"],
        depthEdfPenalized = summary(heavilyPenalized)$s.table[2, "edf"]), 4)
round(c(penalizedAIC = AIC(heavilyPenalized),
        linearAIC = AIC(quakeLinear),
        smoothAIC = AIC(quakeSmooth)), 2)
```

```
magEdfEstimated depthEdfEstimated   magEdfPenalized depthEdfPenalized 
           6.6112            7.8526            1.0000            1.0000 
           
penalizedAIC    linearAIC    smoothAIC 
     8052.75      8052.75      7807.57 
```

With the penalty set very high, each smooth collapses to one degree of freedom and the model becomes the linear one.

## Letting the Model Drop a Term {#shrinkage}

The default penalty cannot remove a term. It can flatten a curve to a line, and a line still has a slope. If you want the model to be able to discard a predictor, you need a penalty that reaches the flat function too.

`select = TRUE` adds one. Each smooth gets a second penalty on the part the first one cannot see, so the whole term can shrink to zero.

```r
set.seed(3)
quakes$noise <- rnorm(nrow(quakes))

withNoise  <- gam(stations ~ s(mag) + s(depth) + s(noise),
                  family = poisson(link = "log"), data = quakes,
                  method = "REML")
withSelect <- gam(stations ~ s(mag) + s(depth) + s(noise),
                  family = poisson(link = "log"), data = quakes,
                  method = "REML", select = TRUE)

selectTable <- data.frame(
  term = rownames(summary(withNoise)$s.table),
  edfOrdinary = summary(withNoise)$s.table[, "edf"],
  edfSelected = summary(withSelect)$s.table[, "edf"],
  pValueOrdinary = summary(withNoise)$s.table[, "p-value"],
  pValueSelected = summary(withSelect)$s.table[, "p-value"],
  row.names = NULL)
selectTable[, -1] <- round(selectTable[, -1], 4)
selectTable
```

```
      term edfOrdinary edfSelected pValueOrdinary pValueSelected
1   s(mag)      6.5404      6.4747         0.0000         0.0000
2 s(depth)      7.8450      7.7060         0.0000         0.0000
3 s(noise)      3.0260      2.2314         0.0635         0.0279
```

![](../assets/images/gam-glm-series-plots/3-shrinkage.png)

`noise` is a column of random numbers with no relationship to anything. Under the ordinary penalty its edf cannot reach zero, so a small amount of curve survives. Under `select = TRUE` the term is free to disappear, and it does.

This is the shrinkage from Part 6 of the regression series, but clearly seen in a different form. There it shrank coefficients. Here it shrinks whole functions. The same warning applies, which is that a term the procedure dropped is not a term with no effect, and selection that depends on the data is not stable enough to report as a finding on its own.

## gam.check and the k-index {#gam-check}

`gam.check()` does two things. It draws four residual plots, which you already know how to read from Part 2, and it runs a test that is specific to GAMs.

```r
gam.check(quakeSmooth)
```

```
Method: REML   Optimizer: outer newton
full convergence after 5 iterations.
Gradient range [-5.526074e-07,1.276646e-05]
(score 3927.069 & scale 1).
Hessian positive definite, eigenvalue range [1.538344,2.027988].
Model rank =  19 / 19 

Basis dimension (k) checking results. Low p-value (k-index<1) may
indicate that k is too low, especially if edf is close to k'.

           k'  edf k-index p-value  
s(mag)   9.00 6.61    0.92   0.015 *
s(depth) 9.00 7.85    1.04   0.905  
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1
```

![](../assets/images/gam-glm-series-plots/3-gam-check.png)

The k-index is interesting. It asks whether there is pattern left in the residuals at a finer scale than the fitted smooth can follow. If there is, the basis may have been too small and the curve was not allowed to go where the data wanted.

Read it as a pair. A k-index below 1 with a small p-value says raise `k` for that term and refit. A k-index near or above 1 says the basis was large enough, whatever `k` you used.

```r
tooSmall <- gam(stations ~ s(mag, k = 3) + s(depth, k = 3),
                family = poisson(link = "log"), data = quakes,
                method = "REML")
k.check(tooSmall)
k.check(quakeSmooth)
```

```
> k.check(tooSmall)
         k'      edf   k-index p-value
s(mag)    2 1.991748 0.8953286    0.00
s(depth)  2 1.954802 1.0195832    0.74

> k.check(quakeSmooth)
         k'      edf   k-index p-value
s(mag)    9 6.611236 0.9221536  0.0075
s(depth)  9 7.852558 1.0373492  0.8775
```

> The common mistake here is treating a flagged k-index as evidence the model is wrong. It is evidence the basis was too small, which is a simple fix.

## Concurvity {#concurvity}

Part 2 of the regression series measured redundancy between predictors with the variance inflation factor. Curves can be redundant in a way a straight line cannot, because one predictor may be reproducible as a nonlinear function of another even when their correlation is near zero. That is concurvity, and `mgcv` measures it.

```r
spatialModel <- gam(stations ~ s(mag) + s(depth) + s(lat) + s(long),
                    family = poisson(link = "log"), data = quakes,
                    method = "REML")

round(concurvity(spatialModel, full = TRUE), 3)
round(concurvity(quakeSmooth, full = TRUE), 3)
```

```
> round(concurvity(spatialModel, full = TRUE), 3)
         para s(mag) s(depth) s(lat) s(long)
worst       0  0.189    0.887  0.875   0.934
observed    0  0.147    0.620  0.724   0.463
estimate    0  0.128    0.821  0.735   0.513

> round(concurvity(quakeSmooth, full = TRUE), 3)
         para s(mag) s(depth)
worst       0  0.116    0.116
observed    0  0.090    0.088
estimate    0  0.075    0.066
```

Depth, latitude and longitude all describe position along the same subduction zone, so each one is partly recoverable from the other two. Values run from 0 to 1, and anything above about 0.8 means the terms involved are close to interchangeable, so their individual shapes are not identified even though the fit as a whole is fine.

```r
round(summary(quakeSmooth)$s.table[, "edf"], 3)
round(summary(spatialModel)$s.table[, "edf"], 3)
round(c(twoSmoothAIC = AIC(quakeSmooth),
        fourSmoothAIC = AIC(spatialModel)), 2)
```

```
> round(summary(quakeSmooth)$s.table[, "edf"], 3)
  s(mag) s(depth) 
   6.611    7.853 
   
> round(summary(spatialModel)$s.table[, "edf"], 3)
  s(mag) s(depth)   s(lat)  s(long) 
   6.079    8.010    3.977    1.006 
   
> round(c(twoSmoothAIC = AIC(quakeSmooth),
+         fourSmoothAIC = AIC(spatialModel)), 2)
 twoSmoothAIC fourSmoothAIC 
      7807.57       7683.25 
```

Compare the depth edf between the two models. High concurvity does not break the prediction, and it does break the interpretation of any one curve. The advice is the same as Part 2's advice on the lasso with correlated predictors.

## What a GAM Does Not Give You {#limits}

**No single number for an effect.** There is no slope to report and no odds ratio to exponentiate. 

**Approximate p-values.** The smoothing parameter was estimated from the data that the test then uses. The p-values in the smooth table do not fully account for that, and they are optimistic.

**Nothing about causes.** The same caution as every other model in this series. 

**Poor extrapolation.** This one is worse than for a GLM. Outside the range of the data a smooth has very little beneficial information. With our standard linear regression, a straight line extrapolates wrongly in a predictable direction. A smooth extrapolates in whatever direction the basis happens to point.

# YOU TRY! {#you-try}

Work through these for the next 15 minutes. Both datasets come with R.

```r
library(MASS)
data(mcycle)      # 133 readings, head acceleration after a motorcycle impact
data(airquality)
air <- airquality[complete.cases(airquality), ]
```

**Part 1. Fit a smooth.** Fit `gam(accel ~ s(times), data = mcycle, method = "REML")`. Report the edf and plot the fitted curve over the data. Could a quadratic have done this?

**Part 2. Find the ceiling.** Refit with `k = 5`, `k = 20`, and `k = 50`. Which changes between the three fits, the estimated edf or the fitted curve? Explain the result to the person next to you.

**Part 3. Break it both ways.** Refit at `sp = 1e-6` and at `sp = 1e6`. Describe each fit in one sentence, and say which part of the penalized objective is winning in each case.

**Part 4. Against a line.** Fit `lm(accel ~ times)` and compare it with the GAM by AIC and by eye. By how much does the deviance explained change?

**Part 5. Several smooths.** Fit `Ozone ~ s(Temp) + s(Wind) + s(Solar.R)` on `air`, with `family = Gamma(link = "log")`. Which smooths come back with an edf near 1?

**Part 6. Simplify.** Refit those terms as parametric, leaving the rest smooth. Does AIC prefer the simpler model? Report both numbers.

**Part 7. Check the basis.** Run `gam.check()`. Does any k-index get flagged? If one does, raise that `k` and refit before drawing any conclusion from the model.

**Part 8. Check the overlap.** Run `concurvity(model, full = TRUE)`. Temperature and solar radiation are related in an obvious physical way. Does the number reflect it, and what does that mean for reporting the `s(Temp)` curve on its own?

# So... what did we learn? {#summary}

1. A GAM replaces $\beta_j x_j$ with $f_j(x_j)$ and changes nothing else. The family, the link, and the additivity all survive, so every GLM is a GAM with its smooths held straight.
2. A smooth is a weighted sum of fixed basis functions. The functions are chosen before fitting, and only the weights are estimated, which makes a smooth a linear model wearing a different hat.
3. An unpenalized regression spline swaps one problem for another. You stop specifying the shape and start specifying the flexibility, and the fit is sensitive to that choice.
4. The penalty charges for curvature, through $\lambda \boldsymbol{\beta}^{\top}\mathbf{S}\boldsymbol{\beta}$, and $\lambda$ is chosen by the data. REML is the way to choose it.
5. An infinite penalty leaves a straight line rather than nothing, because the penalty cannot see a straight line.
6. `k` is a ceiling and $\lambda$ does the choosing. Raising `k` past what the data support changes the fit very little, which is the opposite of what happens with an unpenalized basis.
7. Effective degrees of freedom generalize parameter counting. An edf near 1 means the term is linear, and the model worked that out without being asked.
8. A dispersion statistic cannot tell a variance problem from a shape problem. Check the shape before reaching for a quasi-Poisson or a negative binomial.
9. The quadratic is a global fix for a local problem. A smooth lets what happens at one end of the range stop mattering at the other.
10. The basis choice matters much less than the penalty. Three bases produced one curve.
11. `mgcv` constrains every smooth to sum to zero, so the intercept of a GAM is the value for an average observation and is not comparable across specifications.
12. `select = TRUE` adds a second penalty that can remove a term, and a term it removes is still not a term with no effect.
13. The k-index says whether the basis was too small, which is a smaller problem than a model that is wrong and a much easier one to fix.
14. Concurvity is collinearity for curves. It leaves prediction intact and makes any single smooth hard to interpret on its own.

# Next Time {#next-time}

**Part 4: Interpreting Generalized Additive Models.** Today produced curves. Next session is about reading them without overclaiming. We work on describing a nonlinear relationship in plain language. We look at where the uncertainty band comes from and why a band drawn pointwise is not a band for the whole curve. We take the effective degrees of freedom apart, so that a term with an edf of 7 can be told from a term with an edf of 1.3 in the write-up as well as in the table. And we spend time on the diagnostics that separate a model that is too simple from one that is unnecessarily complex, including the case where a smooth is fitting a handful of observations at the edge of the data and the band quietly admits it.

# References {#references}

**The framework.**

- Hastie, T. and Tibshirani, R. (1986). Generalized additive models. *Statistical Science*, 1(3), 297-310. The original paper.
- Hastie, T. and Tibshirani, R. (1990). *Generalized Additive Models*. Chapman and Hall.
- Wood, S. N. (2017). *Generalized Additive Models: An Introduction with R*, 2nd edition. CRC Press. The reference for everything in this session, and the book behind `mgcv`. Chapters 4 and 5 cover bases and penalties.

**Bases, penalties, and how mgcv chooses.**

- Eilers, P. H. C. and Marx, B. D. (1996). Flexible smoothing with B-splines and penalties. *Statistical Science*, 11(2), 89-121. The P-spline construction built by hand in Part A.
- Wood, S. N. (2003). Thin plate regression splines. *Journal of the Royal Statistical Society Series B*, 65(1), 95-114. The default basis in `s()`.

**Data.**

- Venables, W. N. and Ripley, B. D. (2002). *Modern Applied Statistics with S*, 4th edition. Springer.
- Run `?quakes`, `?mcycle` and `?airquality` for the variable definitions and original sources.

  </div>
</div>

<script>
document.addEventListener('DOMContentLoaded', function () {
  var links = Array.prototype.slice.call(
    document.querySelectorAll('.ws-toc nav a'));
  var targets = links.map(function (a) {
    return document.getElementById(a.getAttribute('href').slice(1));
  });
  function update() {
    var best = -1;
    for (var i = 0; i < targets.length; i++) {
      if (targets[i] && targets[i].getBoundingClientRect().top <= 90) best = i;
    }
    links.forEach(function (a, i) { a.classList.toggle('active', i === best); });
  }
  window.addEventListener('scroll', update, { passive: true });
  update();
});
</script>
