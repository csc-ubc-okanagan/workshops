---
title: "GLMs and GAMs in R (Part 4): Interpreting Generalized Additive Models"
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

# GLMs and GAMs in R (Part 4): Interpreting Generalized Additive Models

<div class="ws-page">

  <aside class="ws-toc">
    <div class="ws-toc-title">On this page</div>
    <nav>
      <ul>
        <li><a href="#what-you-will-learn">What You Will Learn</a></li>
        <li><a href="#setup">Setup</a></li>
        <li><a href="#part-a">A. Reading a Smooth</a></li>
        <li class="sub"><a href="#three-scales">Three scales</a></li>
        <li class="sub"><a href="#two-errors">Two standard errors</a></li>
        <li class="sub"><a href="#density">Where the data are</a></li>
        <li class="sub"><a href="#derivative">The derivative</a></li>
        <li class="sub"><a href="#the-sentence">Writing the sentence</a></li>
        <li class="sub"><a href="#edf-gallery">Reading an edf by eye</a></li>
        <li><a href="#part-b">B. The Uncertainty of a Shape</a></li>
        <li class="sub"><a href="#distribution-over-curves">A distribution over curves</a></li>
        <li class="sub"><a href="#posterior-curves">Drawing curves</a></li>
        <li class="sub"><a href="#simultaneous">Pointwise against simultaneous</a></li>
        <li class="sub"><a href="#unconditional">Is lambda uncertain?</a></li>
        <li><a href="#part-c">C. Too Simple, Too Complex, Unsupported</a></li>
        <li class="sub"><a href="#too-simple">Too simple</a></li>
        <li class="sub"><a href="#too-complex">Too complex</a></li>
        <li class="sub"><a href="#unsupported">Unsupported</a></li>
        <li class="sub"><a href="#checklist">A checklist</a></li>
        <li><a href="#you-try">YOU TRY!</a></li>
        <li><a href="#summary">So... what did we learn?</a></li>
        <li><a href="#next-time">Next Time</a></li>
        <li><a href="#references">References</a></li>
      </ul>
    </nav>
  </aside>

  <div class="ws-body" markdown="1">

> Part 3 of this series showed us how to produce curves, which we called 'smooths'. 
A curve is harder to report than a coefficient, because there is no number to quote 
and no sign to check. The temptation is to describe every bend you can see. 
Today we read a fitted smooth properly. Three scales, and which question each 
one answers. The derivative, which is where the language comes from. 
The difference between a band for one point and a band for the whole curve. 
And three ways a GAM can go wrong, which look similar in a summary and require 
different fixes.

## What You Will Learn {#what-you-will-learn}

By the end of this session you will be able to:

1. Plot one smooth on three scales, and say which question each plot answers.
2. Tell the two standard errors `predict()` offers apart, and say when the intercept's uncertainty belongs in the band.
3. Judge a curve against the data underneath it rather than on its own.
4. Compute the derivative of a smooth with an interval, and use it to find where the relationship is resolved.
5. Write a one-sentence description of a nonlinear effect that does not overclaim.
6. Match an effective degrees of freedom to a shape by eye.
7. Draw curves from the fitted model, and judge which features survive the uncertainty.
8. Build a simultaneous interval, and say why a pointwise one is not necessarily the most informative.
9. Separate a model that is too simple from one that is too complex from one the data does not support.

## Setup {#setup}

 We keep the earthquake model from Part 3 and the same simulation, built from the 
 same function and the same seed, so the two sessions line up.

```r
packages <- c("ggplot2")
toInstall <- packages[!(packages %in% installed.packages()[, "Package"])]
if (length(toInstall)) install.packages(toInstall)

library(ggplot2)
library(mgcv)          
library(MASS)          
theme_set(theme_classic(base_size = 14))

data(quakes)
quakeSmooth <- gam(stations ~ s(mag) + s(depth),
                   family = poisson(link = "log"), data = quakes,
                   method = "REML")

trueFunction <- function(x) {
  0.2 * x^11 * (10 * (1 - x))^6 + 10 * (10 * x)^3 * (1 - x)^10
}
set.seed(2026)
simData <- data.frame(x = sort(runif(200)))
simData$truth <- trueFunction(simData$x)
simData$y <- simData$truth + rnorm(200, sd = 2)

round(summary(quakeSmooth)$s.table, 4)
```

```
            edf Ref.df    Chi.sq p-value
s(mag)   6.6112 7.7070 9879.2986       0
s(depth) 7.8526 8.6535  199.3405       0
```

Two helpers we define here will do the repetitive work for us. The first builds a grid that varies one predictor and holds the others at their median,which is the profile every plot below is conditional on. 
The second finds the columns of the model matrix belonging to one smooth, which is how we isolate a single term.

```r
smoothGrid <- function(data, variable, n = 200) {
  grid <- data.frame(mag = median(data$mag), depth = median(data$depth))
  grid <- grid[rep(1, n), ]
  grid[[variable]] <- seq(min(data[[variable]]), max(data[[variable]]),
                          length.out = n)
  grid
}

smoothColumns <- function(model, variable, grid) {
  columns <- colnames(predict(model, grid[1, , drop = FALSE],
                              type = "lpmatrix"))
  grepl(paste0("s(", variable, ")"), columns, fixed = TRUE)
}
```

# Part A: Reading a Smooth {#part-a}

## Three Scales {#three-scales}

Part 3 of this series plotted the partial effect of a variable/feature and then we moved on. 

There are three plots of one smooth which all tell a different story.

```r
depthGrid <- smoothGrid(quakes, "depth")
depthTerms <- predict(quakeSmooth, depthGrid, type = "terms", se.fit = TRUE)
partial <- data.frame(
  depth = depthGrid$depth,
  fit = depthTerms$fit[, "s(depth)"],
  se = depthTerms$se.fit[, "s(depth)"])
depthLink <- predict(quakeSmooth, depthGrid, type = "link", se.fit = TRUE)

pick <- c(1, 70, 140, 200)
round(data.frame(
  depth = depthGrid$depth[pick],
  linkPartial = partial$fit[pick],
  multiplier = exp(partial$fit[pick]),
  fittedCount = exp(depthLink$fit[pick])), 4)
```

```
         depth linkPartial multiplier fittedCount
1      40.0000     -0.1562     0.8554     23.6330
1.69  261.9095      0.0242     1.0245     28.3048
1.139 487.0352      0.0820     1.0855     29.9914
1.199 680.0000      0.2568     1.2927     35.7165
```

![](../assets/images/gam-glm-series-plots/4-three-scales.png)

**The partial effect on the link scale.** This is what `plot.gam()` and `gratia::draw()` show.  It is centred at zero because of the sum-to-zero constraint introduced in Part 3, so the zero line means "an average earthquake" rather than "no stations". Use it to show the shape.

**The same curve exponentiated.** Now the reference value is 1 and the units are multiplicative. A partial effect of 0.5 on the log scale is a factor of $e^{0.5} = 1.65$, so that depth is associated with 65 percent more reporting stations than an average earthquake. Use it when you want to report a magnitude.

**The fitted response.** This holds magnitude at its median and predicts the count, so it has the units of the data and it sits above zero. Use it to show what the model actually predicts. It depends on the profile you chose, which the first two do not.

The mistake to avoid is quoting a number from the first panel in the units of the third. A partial effect of 0.5 is not half a station.

## Two Standard Errors {#two-errors}

`predict()` offers two error estimates for the same curve.

```r
itermsFit <- predict(quakeSmooth, depthGrid, type = "iterms", se.fit = TRUE)

round(data.frame(
  depth = depthGrid$depth[pick],
  seTerms = depthTerms$se.fit[pick, "s(depth)"],
  seIterms = itermsFit$se.fit[pick, "s(depth)"],
  ratio = itermsFit$se.fit[pick, "s(depth)"] /
    depthTerms$se.fit[pick, "s(depth)"]), 5)
```

```
         depth seTerms seIterms   ratio
1      40.0000 0.01626  0.01759 1.08220
1.69  261.9096 0.01846  0.01944 1.05303
1.139 487.0352 0.01901  0.01985 1.04415
1.199 680.0000 0.05413  0.05435 1.00415
```

`type = "terms"` gives the uncertainty of the centred smooth on its own, so the band answers "how well do we know the shape". `type = "iterms"` folds in the uncertainty of the intercept,  so the band answers "how well do we know the level as well as the shape". `plot.gam()` reaches the second through its `seWithMean` argument.

Neither is wrong. Use `"terms"` when the purpose is to report on the shape and `"iterms"` when the curve will be read as a level. 

## Where the Data Are {#density}

A smooth will draw a curve across the whole range you give it, including stretches holding almost no observations. 
The band is the only part of the figure where you can notice this.

```r
magGrid <- smoothGrid(quakes, "mag")
magTerms <- predict(quakeSmooth, magGrid, type = "terms", se.fit = TRUE)
magPartial <- data.frame(
  mag = magGrid$mag,
  fit = magTerms$fit[, "s(mag)"],
  lower = magTerms$fit[, "s(mag)"] - 1.96 * magTerms$se.fit[, "s(mag)"],
  upper = magTerms$fit[, "s(mag)"] + 1.96 * magTerms$se.fit[, "s(mag)"])
magPartial$width <- magPartial$upper - magPartial$lower

magBins <- cut(quakes$mag, breaks = seq(4, 6.5, by = 0.25),
               include.lowest = TRUE)
round(data.frame(
  events = as.vector(table(magBins)),
  binMidpoint = seq(4.125, 6.375, by = 0.25),
  bandWidthThere = approx(magPartial$mag, magPartial$width,
                          xout = seq(4.125, 6.375, by = 0.25))$y), 3)
```

```
   events binMidpoint bandWidthThere
1     191       4.125          0.056
2     293       4.375          0.038
3     199       4.625          0.036
4     166       4.875          0.043
5      72       5.125          0.048
6      55       5.375          0.058
7      17       5.625          0.077
8       5       5.875          0.115
9       1       6.125          0.169
10      1       6.375          0.298
```

![](../assets/images/gam-glm-series-plots/4-density.png)

Read the two columns of that table against each other. The band widens as the earthquakes thin out. 
Part 1 of this series noted that few of these events exceed magnitude 6, and the band at the top of 
the range is where that shows up.

**Putting a rug on every smooth you plot.** It stops a reader describing a feature that rests 
on four observations, as they can now see where most of the data lives.

## The Derivative {#derivative}

A smooth has no single slope, which is the point of fitting one. It has a slope at every value 
of the predictor, and that slope has a standard error like anything else.

The slope is a linear function of the coefficients, so it can be built from the model matrix. 
Shift the grid by a small amount, difference the two model matrices, and divide.

$$\hat{f}'(x) \approx \frac{\left[\mathbf{X}(x + \varepsilon) - \mathbf{X}(x)\right]\hat{\boldsymbol{\beta}}}{\varepsilon}$$

Writing $\mathbf{X}_d$ for that difference matrix, the standard error follows from 
the same covariance matrix used everywhere else in this series.

$$\widehat{\text{Var}}\!\left(\hat{f}'(x)\right) = \mathbf{X}_d \, \widehat{\text{Var}}(\hat{\boldsymbol{\beta}}) \, \mathbf{X}_d^{\top}$$

```r
smoothDerivative <- function(model, variable, data, n = 200, eps = 1e-5) {
  grid <- smoothGrid(data, variable, n)
  shifted <- grid
  shifted[[variable]] <- grid[[variable]] + eps
  X0 <- predict(model, grid, type = "lpmatrix")
  X1 <- predict(model, shifted, type = "lpmatrix")
  Xd <- (X1 - X0) / eps
  Xd[, !smoothColumns(model, variable, grid)] <- 0
  slope <- as.vector(Xd %*% coef(model))
  se <- sqrt(rowSums((Xd %*% vcov(model)) * Xd))
  out <- data.frame(x = grid[[variable]], slope = slope,
                    lower = slope - 1.96 * se, upper = slope + 1.96 * se)
  out$verdict <- ifelse(out$lower > 0, "increasing",
                        ifelse(out$upper < 0, "decreasing", "flat"))
  out
}

depthSlope <- smoothDerivative(quakeSmooth, "depth", quakes)
round(depthSlope[pick, c("x", "slope", "lower", "upper")], 5)
table(depthSlope$verdict)
```

```
             x    slope    lower    upper
1      40.0000  0.00247  0.00132  0.00361
1.69  261.9096 -0.00136 -0.00232 -0.00040
1.139 487.0352 -0.00009 -0.00096  0.00078
1.199 680.0000  0.00369  0.00170  0.00569

decreasing       flat increasing 
        23         93         84 
```

Zeroing the columns that do not belong to this smooth is what makes the result read as
the derivative of one term rather than of the whole linear predictor. 
`gratia::derivatives()` does the same calculation with more options.

Now collapse those 200 derivative results and describe general behaviours, which is
likely what we are interested in.

```r
runs <- rle(depthSlope$verdict)
data.frame(
  verdict = runs$values,
  fromDepth = round(depthSlope$x[cumsum(c(1, head(runs$lengths, -1)))], 1),
  toDepth = round(depthSlope$x[cumsum(runs$lengths)], 1))
```

```
verdict fromDepth toDepth
1  increasing      40.0   101.1
2        flat     104.3   155.8
3  increasing     159.0   213.7
4        flat     216.9   249.0
5  decreasing     252.3   297.3
6        flat     300.5   332.7
7  increasing     335.9   403.4
8        flat     406.6   541.7
9  decreasing     544.9   567.4
10       flat     570.7   602.8
11 increasing     606.0   680.0
```

![](../assets/images/gam-glm-series-plots/4-derivative.png)

Where the interval sits clear of zero, the direction of the relationship is resolved 
and you may describe it. Where the interval straddles zero, the curve may be rising, 
falling, or flat, and the honest description is that the relationship is not resolved there.
That is why in the plot you see regions marked as "flat" when they are not totally flat.

Note what this does to a turning point. The peak of a curve is where the derivative crosses zero, 
and the interval around the derivative is widest near that crossing. 
A GAM rarely resolves the location of a peak well, even when it resolves the rise and the fall on either side.

## Writing the Sentence {#the-sentence}

With the derivative in hand, a nonlinear effect can be described nicely. 
A usable sentence has four parts.

1. Direction, over named stretches of the predictor.
2. Magnitude, on the response scale, between two stated points.
3. Where the relationship is not resolved.
4. The conditioning, meaning what else was held fixed.

Compare two attempts at the same result.

> **Weak.** "There was a significant nonlinear effect of depth on the number of reporting stations (edf = 5.2, p < 0.001), as shown in Figure 2."

That sentence reports that a curve exists. The reader learns the shape is not a line and nothing else. The p-value tests whether the term is flat in general, which might only be useful if it was, indeed, flat everywhere.

> **Better.** "Holding magnitude at its median, the expected number of reporting stations falls with depth between about X and Y kilometres, by a factor of roughly Z across that range, and is flat beyond about W kilometres, where fewer than N earthquakes were recorded."

One more habit worth mentioning. If a feature of the curve would change your conclusion, check that it survives Part B below, before you come to any conclusions.

## Reading an edf by Eye {#edf-gallery}

Part 3 of this series defined effective degrees of freedom and said that 1 means a straight line. 
Reporting an edf of 5.2 to a reader who cannot picture it does not help them. 
Here are four known shapes fitted the same way.

```r
set.seed(14)
galleryTruths <- list(
  "a straight line" = function(x) 2 * x,
  "one bend" = function(x) 4 * (x - 0.5)^2,
  "two turns" = function(x) sin(2 * pi * x),
  "four turns" = function(x) sin(4 * pi * x))
```

![](../assets/images/gam-glm-series-plots/4-edf-gallery.png)

The pattern is worth memorizing, loosely. An edf near 1 is a line. Near 2 is one gentle bend. 
Between 3 and 5 there are a couple of turns. Above about 6 the curve has real structure in it, 
and that is the point at which to start asking whether the structure is supported.

These are rough descriptors. The edf depends on the noise and the sample size as well as the shape.
Treat the number as a hint about complexity and the figure as the description.

# Part B: The Uncertainty of a Shape {#part-b}

## A Distribution Over Curves {#distribution-over-curves}

The penalty from Part 3 of this series is worth mentioning again. Penalizing $\boldsymbol{\beta}^{\top}\mathbf{S}\boldsymbol{\beta}$ 
is the same as putting a prior on the coefficients that prefers flat functions, 
which makes the fitted model a posterior rather than a point estimate.

$$\boldsymbol{\beta} \mid \mathbf{y} \; \sim \; N\!\left(\hat{\boldsymbol{\beta}}, \; \mathbf{V}_{\beta}\right)$$

Every band in `mgcv` comes from that distribution. So does everything in this part of the session, 
and so did the simulation in Part 2 of this series, which is the same tool applied to a GLM.

```r
conditional <- vcov(quakeSmooth)
unconditional <- vcov(quakeSmooth, unconditional = TRUE)
round(c(conditionalTrace = sum(diag(conditional)),
        unconditionalTrace = sum(diag(unconditional)),
        edf = sum(quakeSmooth$edf),
        edfAccountingForLambda = sum(quakeSmooth$edf2)), 4)
```

```
      conditionalTrace     unconditionalTrace                    edf edfAccountingForLambda 
                0.3766                 0.4399                15.4638                16.8333 
```

So there are two versions of the matrix, and the differences between them are what we want to discuss. 
The default is conditional on the smoothing parameter, as though $\lambda$ had been handed to you. 
`unconditional = TRUE` corrects for $\lambda$ having been estimated from the same data, 
which needs the model to have been fitted with `method = "REML"` or `"ML"`.

## Drawing Curves {#posterior-curves}

A band shows the uncertainty at each point separately.
Drawing the entire curve shows what the uncertainty means for the shape, which is a different question and usually the one being asked.

```r
designDepth <- predict(quakeSmooth, depthGrid, type = "lpmatrix")
depthCols <- smoothColumns(quakeSmooth, "depth", depthGrid)

set.seed(2026)
posteriorDraws <- mvrnorm(60, coef(quakeSmooth), unconditional)
posteriorCurves <- designDepth[, depthCols] %*%
  t(posteriorDraws[, depthCols])

round(c(depth = depthGrid$depth[140],
        fittedValue = partial$fit[140],
        drawMean = mean(posteriorCurves[140, ]),
        drawSd = sd(posteriorCurves[140, ]),
        standardErrorThere = partial$se[140]), 4)
```

```
             depth        fittedValue           drawMean             drawSd standardErrorThere 
          487.0352             0.0820             0.0782             0.0177             0.0190 
```

![](../assets/images/gam-glm-series-plots/4-posterior-curves.png)

The standard deviation of the draws at any depth reproduces the standard error there, 
so nothing new has been invented. What is new is that each line is a curve the data would not rule out.

A bend that appears in some draws and reverses in others is the model's uncertainty shining.

## Pointwise Against Simultaneous {#simultaneous}

Here is the problem with the band drawn so far. It covers the true value at any single chosen $x$ 
about 95 percent of the time. The true curve has to stay inside it at every $x$ at once, 
and the chance of that is a lot lower than 95 percent.

Almost every sentence people write about a smooth is a statement about the whole curve. 
However, the band they drew was not.

A simultaneous band fixes this by using a larger multiplier than 1.96. The multiplier is found 
by simulating from the posterior and recording, for each simulated curve, 
the largest standardized deviation anywhere along it.

$$m = \max_{x} \left| \frac{\hat{f}_{\text{sim}}(x) - \hat{f}(x)}{\text{se}\!\left(\hat{f}(x)\right)} \right|$$

The 95th percentile of those maxima replaces 1.96.

```r
simultaneousBand <- function(model, grid, variable, level = 0.95,
                             nsim = 10000) {
  design <- predict(model, grid, type = "lpmatrix")
  columns <- smoothColumns(model, variable, grid)
  Xs <- design[, columns]
  Vb <- vcov(model, unconditional = TRUE)[columns, columns]
  fit <- as.vector(Xs %*% coef(model)[columns])
  se <- sqrt(rowSums((Xs %*% Vb) * Xs))
  draws <- mvrnorm(nsim, rep(0, ncol(Xs)), Vb)
  deviations <- abs(sweep(Xs %*% t(draws), 1, se, "/"))
  critical <- quantile(apply(deviations, 2, max), probs = level, type = 8)
  data.frame(x = grid[[variable]], fit = fit, se = se,
             critical = as.numeric(critical),
             pointwiseLower = fit - 1.96 * se,
             pointwiseUpper = fit + 1.96 * se,
             simultaneousLower = fit - critical * se,
             simultaneousUpper = fit + critical * se)
}

depthBands <- simultaneousBand(quakeSmooth, depthGrid, "depth")
round(c(pointwiseMultiplier = 1.96,
        simultaneousMultiplier = depthBands$critical[1],
        meanPointwiseWidth = mean(depthBands$pointwiseUpper -
                                    depthBands$pointwiseLower),
        meanSimultaneousWidth = mean(depthBands$simultaneousUpper -
                                       depthBands$simultaneousLower)), 4)
```

```
pointwiseMultiplier simultaneousMultiplier     meanPointwiseWidth  meanSimultaneousWidth 
             1.9600                 3.0697                 0.0789                 0.1235 
```

![](../assets/images/gam-glm-series-plots/4-simultaneous.png)

Which one to draw depends on the claim.

**Pointwise,** when the statement concerns one location. For example, 
"At 600 kilometres the effect is negative" is a claim about one depth.

**Simultaneous,** when the statement concerns the shape. 
"The effect falls and then levels off" is a claim about the whole curve, and it 
should be checked against the wider band.

## Is Lambda Uncertain? {#unconditional}

One piece of uncertainty is left out by default. The smoothing parameter was estimated, 
and the usual band treats it as known.

```r
conditionalSe <- {
  Xs <- designDepth[, depthCols]
  sqrt(rowSums((Xs %*% vcov(quakeSmooth)[depthCols, depthCols]) * Xs))
}

round(data.frame(
  depth = depthGrid$depth[pick],
  seConditional = conditionalSe[pick],
  seUnconditional = depthBands$se[pick],
  ratio = depthBands$se[pick] / conditionalSe[pick]), 5)
```

```
         depth seConditional seUnconditional   ratio
1      40.0000       0.01626         0.01701 1.04647
1.69  261.9096       0.01846         0.01854 1.00399
1.139 487.0352       0.01901         0.01938 1.01983
1.199 680.0000       0.05413         0.06308 1.16539
```

![](../assets/images/gam-glm-series-plots/4-unconditional.png)

The correction is usually modest. Ignoring it makes every band and every smooth p-value 
slightly too confident. 

This is the same shape of problem as Part 6 of the regression series. 
There, the penalty was chosen by cross-validation and the resulting coefficients 
had no honest standard errors at all. A GAM is in better shape, because `mgcv` 
can correct for the selection, and the correction still only covers the smoothing 
parameter and not the choice of model.

# Part C: Too Simple, Too Complex, Unsupported {#part-c}

Three failures that look alike in a summary table and need different responses.

## Too Simple {#too-simple}

The basis was not large enough, so the curve could not follow the signal. 
Part 3 of this series introduced the test. Here's what it might look like when
the basis is too simple

```r
starved <- gam(y ~ s(x, k = 4), data = simData, method = "REML")
adequate <- gam(y ~ s(x, k = 20), data = simData, method = "REML")

round(c(starvedEdf = summary(starved)$s.table[1, "edf"],
        adequateEdf = summary(adequate)$s.table[1, "edf"],
        starvedAIC = AIC(starved), adequateAIC = AIC(adequate)), 3)
k.check(starved)
k.check(adequate)
```

```
 starvedEdf adequateEdf  starvedAIC adequateAIC 
      2.965       8.993     927.534     828.958 
      
> k.check(starved)
     k'      edf   k-index p-value
s(x)  3 2.965042 0.6143368       0

> k.check(adequate)
     k'      edf  k-index p-value
s(x) 19 8.993058 1.068563  0.7775
```

![](../assets/images/gam-glm-series-plots/4-too-simple.png)

The edf has run up against `k`, which means the penalty is not what is limiting the fit, 
and the residuals still have pattern in them against the predictor. 
Either on its own is weak evidence. Together they say raise `k` and refit.

If this situation occurs, the smooth will likely understate the peak and overstate the flat parts, and nothing in the band warns you about this.

## Too Complex {#too-complex}

The opposite problem is that the penalty invents structure (captures noise). 

```r
scenarios <- list(
  "flat" = function(x) rep(0, length(x)),
  "linear" = function(x) 2 * x,
  "curved" = function(x) sin(2 * pi * x))

set.seed(99)
replicates <- 200
simulationResults <- do.call(rbind, Map(function(f, label) {
  out <- t(vapply(seq_len(replicates), function(i) {
    d <- data.frame(x = runif(200))
    d$y <- f(d$x) + rnorm(200, sd = 1)
    fit <- gam(y ~ s(x), data = d, method = "REML")
    table <- summary(fit)$s.table
    c(edf = table[1, "edf"], pValue = table[1, "p-value"])
  }, numeric(2)))
  data.frame(truth = label, edf = out[, "edf"], pValue = out[, "pValue"])
}, scenarios, names(scenarios)))
simulationResults$truth <- factor(simulationResults$truth,
                                  levels = names(scenarios))

summaryTable <- aggregate(cbind(edf, pValue) ~ truth, simulationResults,
                          FUN = mean)
summaryTable$proportionEdfAbove2 <- aggregate(
  edf ~ truth, simulationResults, FUN = function(x) mean(x > 2))$edf
summaryTable$proportionFlagged <- aggregate(
  pValue ~ truth, simulationResults, FUN = function(x) mean(x < 0.05))$pValue
summaryTable[, -1] <- round(summaryTable[, -1], 4)
summaryTable
```

```
   truth    edf pValue proportionEdfAbove2 proportionFlagged
1   flat 1.1796 0.4793               0.060             0.065
2 linear 1.3086 0.0000               0.135             1.000
3 curved 4.8907 0.0000               1.000             1.000
```

![](../assets/images/gam-glm-series-plots/4-simulation-edf.png)

Three columns to read, and each answers a different question.

`edf` against 1 asks whether the penalty keeps a simple truth simple. Read the flat and linear rows.

`proportionEdfAbove2` asks how often a smooth was fitted where we didn't likely require one. Read the same two rows.

`proportionFlagged` against 0.05 is the false positive rate of the smooth p-value, and only the flat row is a fair test of it, because in the linear and curved rows the term genuinely is not flat. Part 3 called these p-values approximate, and this is the column that shows potential concerns with that approximation.

## Unsupported {#unsupported}

The third failure is the one the summary table cannot see at all. The model fits, the diagnostics pass, and part of the curve rests on nothing.

```r
gapData <- subset(simData, x < 0.35 | x > 0.62)
gapFit <- gam(y ~ s(x, k = 20), data = gapData, method = "REML")

gapGrid <- data.frame(x = seq(0, 1, length.out = 300))
gapLink <- predict(gapFit, gapGrid, type = "link", se.fit = TRUE)
gapBand <- data.frame(
  x = gapGrid$x, fit = gapLink$fit,
  lower = gapLink$fit - 1.96 * gapLink$se.fit,
  upper = gapLink$fit + 1.96 * gapLink$se.fit,
  truth = trueFunction(gapGrid$x))
gapBand$inGap <- gapBand$x >= 0.35 & gapBand$x <= 0.62

round(c(observationsRemoved = nrow(simData) - nrow(gapData),
        meanWidthInsideGap = mean(gapBand$upper[gapBand$inGap] -
                                    gapBand$lower[gapBand$inGap]),
        meanWidthOutsideGap = mean(gapBand$upper[!gapBand$inGap] -
                                     gapBand$lower[!gapBand$inGap]),
        worstErrorInsideGap = max(abs(gapBand$fit[gapBand$inGap] -
                                        gapBand$truth[gapBand$inGap]))), 3)
```

```
observationsRemoved  meanWidthInsideGap meanWidthOutsideGap worstErrorInsideGap 
             54.000               3.603               1.736               2.032 
```

![](../assets/images/gam-glm-series-plots/4-gap.png)

The curve crosses the empty strip because a smooth is one function and has to. What it does in there comes from the basis and the penalty rather than from evidence, and the only thing we can determine this by is the width of the band. 
Compare the two width numbers in that table.

The real data has the same problem in a milder form.

```r
round(data.frame(
  magnitude = c(4.5, 5.0, 5.5, 6.0),
  eventsAtOrAbove = sapply(c(4.5, 5.0, 5.5, 6.0),
                           function(m) sum(quakes$mag >= m)),
  bandWidth = approx(magPartial$mag, magPartial$width,
                     xout = c(4.5, 5.0, 5.5, 6.0))$y), 3)
```

```
  magnitude eventsAtOrAbove bandWidth
1       4.5             623     0.037
2       5.0             198     0.046
3       5.5              38     0.065
4       6.0               5     0.137
```

So the rule-of-thumb for writing about a curve. 
**Check how many observations sit under the feature you are about to describe.** 
If the answer is a handful, describe the band instead of the curve, 
or restrict the figure to the range where the data live.

## A Checklist {#checklist}

| What you see | What it usually means | What to do |
|---|---|---|
| edf has run up to `k`, pattern left in residuals, k-index below 1 | Basis too small | Raise `k`, refit, check again |
| High edf, wide band, AIC prefers the simpler model | More flexibility than the data supports | Lower `k`, or `select = TRUE`, or accept the simpler fit |
| Small p-value but edf near 1 | The term matters and is linear | Refit it as a parametric term |
| A wiggle sitting over a sparse stretch of the predictor | Not supported | Report the band, not the wiggle. Consider trimming the range |
| A feature that reverses across posterior draws | Noise | Leave it out of the write-up |
| Band passes through a region with no data | A gap the smooth had to cross | Say so, and do not interpret that stretch |
| Everything passes, curve is smooth, band is narrow | The model is working | Describe direction, magnitude, and turning points |

# YOU TRY! {#you-try}

Work through these for the next 15 minutes. Both datasets come with R, and both models were fitted in Part 3.

```r
library(MASS)
data(mcycle)
data(airquality)
air <- airquality[complete.cases(airquality), ]
```

**Part 1. Three scales.** Fit `gam(accel ~ s(times, k = 20), data = mcycle, method = "REML")` and plot the smooth on all three scales from Part A. Which of the three is the one to show a reader, and why?

**Part 2. The derivative.** Compute the derivative with an interval. Over which stretches of `times` is the slope resolved, and over which is it not?

**Part 3. The sentence.** Write the one-sentence description of the acceleration curve, using only what Part 2 of this exercise supports. Keep it under forty words.

**Part 4. Draw curves.** Draw 60 curves from the fitted model. Which features of the shape survive every draw, and which move?

**Part 5. Simultaneous.** Add a simultaneous band. What is the multiplier, and does any feature you described in Part 3 stop being defensible?

**Part 6. Match edf to shape.** Fit the `airquality` model from Part 3. For each smooth, write down the edf and your guess at the shape before plotting it, then plot it and check.

**Part 7. Small samples.** Run the three-scenario simulation with `n = 50` instead of 200. What happens to the edf distribution under the flat truth, and to the flagged rate?

**Part 8. The thin region.** Find the sparsest stretch of `Solar.R`. Report the band width there against the band width in the densest stretch, and say what that means for interpreting the `s(Solar.R)` curve.

# So... what did we learn? {#summary}

1. One smooth has three plots. The partial effect on the link scale shows the shape, its exponential shows a multiplier, and the fitted response shows what the model predicts for a stated profile. A number from one does not transfer to another.
2. `type = "terms"` gives the uncertainty of the shape and `type = "iterms"` adds the uncertainty of the level. Say which one your figure shows.
3. A curve is drawn across the whole range whether or not there are data there. Put a rug under every smooth.
4. A smooth has no slope, rather, has a slope everywhere. 
5. Where the derivative's interval excludes zero, the direction is resolved. 
6. The location of a peak is the hardest thing for a GAM to pin down, because the derivative's uncertainty is widest where it crosses zero.
7. A usable sentence names direction over stated stretches, magnitude on the response scale, where the relationship is unresolved, and what was held fixed. An edf and a p-value are not a description.
8. An edf is readable with practice. Near 1 is a line, near 2 is one bend, 3 to 5 is a couple of turns, above 6 is real structure worth questioning.
9. A fitted GAM is a distribution over curves, not one curve. Drawing from it is the way to judge whether a bend is a finding.
10. A pointwise band covers one point at the stated rate and the whole curve at a lower one. 
11. The default band treats the smoothing parameter as known. `unconditional = TRUE` corrects for having estimated it, and leaves every interval slightly wider.
12. Too simple, too complex, and unsupported look alike in a summary and need different fixes. Raise `k`, reduce flexibility, or stop interpreting that stretch.

# Next Time {#next-time}

**Part 5: Predicting from GLMs and GAMs.** So far every number we have produced has described the data we fitted to. Next session turns the models outward. We generate predictions from both a GLM and a GAM, on the link scale and the response scale, with the intervals built the right way round, and we separate a confidence interval for a mean from a prediction interval for a new observation, which Part 2 raised and did not finish. Then we evaluate on data the model has not seen. The measure has to match the outcome, so a continuous response, a binary one, and a count each get their own, and we work through why accuracy is the wrong measure for a rare binary outcome and what to use instead. We also meet the ways a smooth misbehaves out of sample, which follows on from today's last section.

# References {#references}

**Inference for smooths.**

- Wood, S. N. (2017). *Generalized Additive Models: An Introduction with R*, 2nd edition. CRC Press. Chapter 6 covers everything in Part B.
- Wood, S. N. (2013). On p-values for smooth components of an extended generalized additive model. *Biometrika*, 100(1), 221-228. Why the smooth table says "approximate".
- Wood, S. N., Pya, N. and Säfken, B. (2016). Smoothing parameter and model selection for general smooth models. *Journal of the American Statistical Association*, 111(516), 1548-1563. The correction behind `unconditional = TRUE`.

**Simultaneous intervals and derivatives.**

- Ruppert, D., Wand, M. P. and Carroll, R. J. (2003). *Semiparametric Regression*. Cambridge University Press. The simulation-based simultaneous band.
- Simpson, G. L. (2018). Modelling palaeoecological time series using generalised additive models. *Frontiers in Ecology and Evolution*, 6, 149. Derivatives and simultaneous intervals, applied and readable.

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
