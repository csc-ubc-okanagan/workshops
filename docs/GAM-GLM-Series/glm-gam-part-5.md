---
title: "GLMs and GAMs in R (Part 5): Predicting from GLMs and GAMs"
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

# GLMs and GAMs in R (Part 5): Predicting from GLMs and GAMs

<div class="ws-page">

  <aside class="ws-toc">
    <div class="ws-toc-title">On this page</div>
    <nav>
      <ul>
        <li><a href="#what-you-will-learn">What You Will Learn</a></li>
        <li><a href="#setup">Setup</a></li>
        <li><a href="#part-a">A. Getting a Prediction Out</a></li>
        <li class="sub"><a href="#scales">Four things predict() gives</a></li>
        <li class="sub"><a href="#mean-interval">An interval for the mean</a></li>
        <li class="sub"><a href="#prediction-interval">An interval for an observation</a></li>
        <li class="sub"><a href="#simulation">What the simulation does</a></li>
        <li class="sub"><a href="#extrapolation">Past the edge of the data</a></li>
        <li><a href="#part-b">B. Out of Sample</a></li>
        <li class="sub"><a href="#splitting">Two ways to split</a></li>
        <li class="sub"><a href="#the-leak">What the leak costs</a></li>
        <li class="sub"><a href="#continuous-measures">Measures for a continuous outcome</a></li>
        <li><a href="#part-c">C. Measures That Match</a></li>
        <li class="sub"><a href="#binary">A binary outcome</a></li>
        <li class="sub"><a href="#proper-scores">Why accuracy is not enough</a></li>
        <li class="sub"><a href="#threshold">The threshold is a decision</a></li>
        <li class="sub"><a href="#count">A count outcome</a></li>
        <li class="sub"><a href="#coverage">Interval coverage</a></li>
        <li class="sub"><a href="#measures-table">Which measure, when</a></li>
        <li><a href="#you-try">YOU TRY!</a></li>
        <li><a href="#summary">So... what did we learn?</a></li>
        <li><a href="#next-time">Next Time</a></li>
        <li><a href="#references">References</a></li>
      </ul>
    </nav>
  </aside>

  <div class="ws-body" markdown="1">

> Everything we have done so far in this series has been an analysis and discussion on the data we have already fitted. A coefficient, a smooth, a deviance, a band, etc.. Today the models are asked about observations they have never seen. 
Three things change. The interval you want is usually not the one Parts 1 to 4 of this series built. 
The way you split the data decides whether the answer you obtain means anything of relevance. 
And the measure has to match the outcome, because a value that works for a weight in grams will mislead you about a yes or no response.

## What You Will Learn {#what-you-will-learn}

By the end of this session you will be able to:

1. Choose between the four things `predict()` returns, and say what each is for.
2. Tell the difference between a confidence interval for a mean, and a prediction interval for a new observation.
3. Get a prediction interval out of any family, GLM or GAM, with one simulation function.
4. Recognise what a GAM does past the edge of its data, and why it is potentially more problematic than what a GLM does.
5. Split data so the test set is a real test, including when observations come in groups.
6. Report a continuous outcome with RMSE and MAE, and read an out-of-sample $R^2$ that has gone negative.
7. Say why accuracy and AUC are not enough for a binary outcome, and use the Brier score and the log score instead.
8. Choose a classification threshold from the costs of the two mistakes rather than from a default.
9. Score a count model, and check whether its prediction intervals cover what they claim.

## Setup {#setup}

New data this session. `ChickWeight` holds 578 weighings of 50 chicks on four diets, taken every two days from hatching to day 21. 
Weight is positive, right-skewed, and more variable as it grows, so Gamma with a log link is the family we choose (from the table in Part 1 of this series).

```r
packages <- c("ggplot2")
toInstall <- packages[!(packages %in% installed.packages()[, "Package"])]
if (length(toInstall)) install.packages(toInstall)

library(ggplot2)
library(mgcv)         
library(MASS)         
theme_set(theme_classic(base_size = 14))

rmse <- function(actual, predicted) sqrt(mean((actual - predicted)^2))
mae  <- function(actual, predicted) mean(abs(actual - predicted))

chick <- ChickWeight
chick$Chick <- factor(as.character(chick$Chick))
chick$Diet <- factor(chick$Diet)

c(rows = nrow(chick), chicks = nlevels(chick$Chick),
  diets = nlevels(chick$Diet))
table(tapply(chick$Diet, chick$Chick, function(x) x[1]))
round(summary(chick$weight), 1)
```

```
 rows chicks  diets 
   578     50      4 
   
> table(tapply(chick$Diet, chick$Chick, function(x) x[1]))
 1  2  3  4 
20 10 10 10 

> round(summary(chick$weight), 1)
Min. 1st Qu.  Median    Mean 3rd Qu.    Max. 
35.0    63.0   103.0   121.8   163.8   373.0 
```

```r
chickGlm <- glm(weight ~ Time * Diet, family = Gamma(link = "log"),
                data = chick)
chickGam <- gam(weight ~ Diet + s(Time, by = Diet, k = 8),
                family = Gamma(link = "log"), data = chick,
                method = "REML")

round(c(glmAIC = AIC(chickGlm), gamAIC = AIC(chickGam),
        glmDispersion = summary(chickGlm)$dispersion,
        gamScale = chickGam$sig2), 4)
```

```
       glmAIC        gamAIC glmDispersion      gamScale 
    5251.1720     5207.8119        0.0454        0.0411 
```

`s(Time, by = Diet)` gives each diet its own growth curve, and the `Diet` term on its own supplies the four intercepts, since a by-factor smooth is not centred the way a plain `s()` is.

> One thing about this data is being ignored on purpose. 
The 578 rows are not 578 independent observations. 
They are 50 chicks weighed twelve times each, 
and two weighings of the same chick are more alike than two weighings of different chicks. 
Nothing today models that. Part B below shows what it costs us, and Part 6 of this series fixes it.

# Part A: Getting a Prediction Out {#part-a}

## Four Things predict() Gives You {#scales}

| `type =` | Returns | Use it for |
|---|---|---|
| `"link"` | The linear predictor $\hat{\eta}$ | Building any interval. Standard errors live here |
| `"response"` | The fitted mean $\hat{\mu}$ | Reporting a number in the units of the data |
| `"terms"`, `"iterms"` | Each term's contribution | Partial effect plots, as in Part 4 |
| `"lpmatrix"` | The model matrix for new data | Anything the other three cannot do |

```r
designOf <- function(model, newdata) {
  if (inherits(model, "gam")) {
    predict(model, newdata, type = "lpmatrix")
  } else {
    model.matrix(delete.response(terms(model)), newdata,
                 contrasts.arg = model$contrasts, xlev = model$xlevels)
  }
}

oneChick <- data.frame(Time = 10,
                       Diet = factor("1", levels = levels(chick$Diet)))
round(c(link = predict(chickGam, oneChick, type = "link"),
        response = predict(chickGam, oneChick, type = "response"),
        expOfLink = exp(predict(chickGam, oneChick, type = "link")),
        lpmatrixColumns = ncol(designOf(chickGam, oneChick))), 4)
```

```
link.1      response.1     expOfLink.1 lpmatrixColumns 
4.5301         92.7660         92.7660         32.0000 
```

A `gam` gives the returned model matrix through `type = "lpmatrix"`.
A `glm` is not as straightforward, which is why `designOf()` function above was created.
Everything in the rest of this workshop needs one or the other.

## An Interval for the Mean {#mean-interval}

The rule from Parts 1 and 2 of this series has not changed. 
Build the interval where the standard errors are, 
then transform both ends.

$$\hat{\mu} = g^{-1}(\hat{\eta}), \qquad \text{interval} = \left[\,g^{-1}\!\left(\hat{\eta} - 1.96\,\text{se}\right),\; g^{-1}\!\left(\hat{\eta} + 1.96\,\text{se}\right)\right]$$

```r
timeGrid <- expand.grid(Time = seq(0, 21, length.out = 150),
                        Diet = factor(levels(chick$Diet),
                                      levels = levels(chick$Diet)))
gridLink <- predict(chickGam, timeGrid, type = "link", se.fit = TRUE)

meanBand <- data.frame(
  timeGrid,
  linkFit = gridLink$fit,
  linkLower = gridLink$fit - 1.96 * gridLink$se.fit,
  linkUpper = gridLink$fit + 1.96 * gridLink$se.fit)
meanBand$fit <- exp(meanBand$linkFit)
meanBand$lower <- exp(meanBand$linkLower)
meanBand$upper <- exp(meanBand$linkUpper)

pick <- which(meanBand$Diet == "1" &
                meanBand$Time %in% meanBand$Time[c(1, 50, 100, 150)])
round(data.frame(
  Time = meanBand$Time[pick],
  linkFit = meanBand$linkFit[pick],
  distanceBelowOnLink = meanBand$linkFit[pick] - meanBand$linkLower[pick],
  distanceAboveOnLink = meanBand$linkUpper[pick] - meanBand$linkFit[pick],
  distanceBelowOnResponse = meanBand$fit[pick] - meanBand$lower[pick],
  distanceAboveOnResponse = meanBand$upper[pick] - meanBand$fit[pick]), 4)
```

```
    Time linkFit distanceBelowOnLink distanceAboveOnLink distanceBelowOnResponse distanceAboveOnResponse
1  0.000  3.7113              0.0695              0.0695                  2.7481                  2.9461
2  6.906  4.2828              0.0446              0.0446                  3.1627                  3.3071
3 13.953  4.8135              0.0456              0.0456                  5.4915                  5.7477
4 21.000  5.2066              0.0680              0.0680                 11.9950                 12.8389
```

![](../assets/images/gam-glm-series-plots/5-prediction-scales.png)

Compare the two pairs of distance columns. 
On the link scale the interval is symmetric by construction, 
because that is where 1.96 standard errors were added and subtracted. 
On the response scale it is not, and the asymmetry grows as the chick gets heavier. 
That asymmetry is resulting from the log link.

## An Interval for an Observation {#prediction-interval}

The band above covers the mean weight of chicks like this one. 
It says nothing about where one new chick will land, and the two get confused often.

Two sources of uncertainty go into a prediction interval and only one goes into a confidence interval.

$$\underbrace{\text{how well we know } \mu}_{\text{in both}} \qquad + \qquad \underbrace{\text{how much } Y \text{ scatters around } \mu}_{\text{prediction interval only}}$$

For a Gaussian response the two add up nicely, as $\sqrt{\hat{\sigma}^2 + \text{se}(\hat{\mu})^2}$. 
For every other family they do not, because the scatter depends on the mean and the distribution is not symmetric. 
So we simulate instead. Draw a coefficient vector, turn it into a mean, then draw an observation from the response distribution at that mean.

$$\boldsymbol{\beta}^{*} \sim N\!\left(\hat{\boldsymbol{\beta}}, \mathbf{V}_{\beta}\right), \qquad \mu^{*} = g^{-1}\!\left(\mathbf{x}^{\top}\boldsymbol{\beta}^{*}\right), \qquad y^{*} \sim \text{Family}\!\left(\mu^{*}, \phi\right)$$

The first step is the simulations from Parts 2 and 4 of this series. 
The second step is new.

```r
scaleOf <- function(model) {
  if (inherits(model, "gam")) model$sig2 else summary(model)$dispersion
}

thetaOf <- function(model) {
  if (!is.null(model$theta)) return(model$theta)
  if (!is.null(model$family$getTheta)) return(model$family$getTheta(TRUE))
  NA_real_
}

predictiveDraws <- function(model, newdata, nsim = 2000) {
  X <- designOf(model, newdata)
  beta <- mvrnorm(nsim, coef(model), vcov(model))
  mu <- model$family$linkinv(X %*% t(beta))
  phi <- scaleOf(model)
  family <- model$family$family
  total <- length(mu)
  simulated <-
    if (family == "gaussian") {
      rnorm(total, as.vector(mu), sqrt(phi))
    } else if (family == "poisson") {
      rpois(total, as.vector(mu))
    } else if (family == "binomial") {
      rbinom(total, 1, as.vector(mu))
    } else if (family == "Gamma") {
      rgamma(total, shape = 1 / phi, scale = as.vector(mu) * phi)
    } else if (grepl("Negative Binomial", family)) {
      rnbinom(total, mu = as.vector(mu), size = thetaOf(model))
    } else {
      stop("add this family to predictiveDraws()")
    }
  matrix(simulated, nrow = nrow(mu), ncol = ncol(mu))
}

predictiveInterval <- function(draws, level = 0.95) {
  edge <- (1 - level) / 2
  quantiles <- t(apply(draws, 1, quantile, probs = c(edge, 1 - edge)))
  data.frame(lower = quantiles[, 1], upper = quantiles[, 2])
}

set.seed(2026)
chickDraws <- predictiveDraws(chickGam, timeGrid)
chickPi <- predictiveInterval(chickDraws)

round(data.frame(
  Time = meanBand$Time[pick],
  fittedMean = meanBand$fit[pick],
  meanLower = meanBand$lower[pick], meanUpper = meanBand$upper[pick],
  predictionLower = chickPi$lower[pick],
  predictionUpper = chickPi$upper[pick]), 2)
```

```
   Time fittedMean meanLower meanUpper predictionLower predictionUpper
1  0.00      40.91     38.16     43.85           26.02           58.30
2  6.91      72.44     69.28     75.75           46.17          104.46
3 13.95     123.16    117.67    128.91           77.94          174.51
4 21.00     182.48    170.48    195.32          117.69          261.16
```

The function `predictiveDraws()` is useful. It covers Gaussian, Poisson, binomial, Gamma and negative binomial distributions,
and it works on a `glm` and a `gam` without changes, and it never needs a formula for the variance of a transformed quantity.

Now check both intervals against the data.

```r
observedDraws <- predictiveDraws(chickGam, chick)
observedPi <- predictiveInterval(observedDraws)
observedLink <- predict(chickGam, chick, type = "link", se.fit = TRUE)
round(c(
  meanIntervalCoverage = mean(
    chick$weight >= exp(observedLink$fit - 1.96 * observedLink$se.fit) &
      chick$weight <= exp(observedLink$fit + 1.96 * observedLink$se.fit)),
  predictionIntervalCoverage = mean(chick$weight >= observedPi$lower &
                                      chick$weight <= observedPi$upper),
  target = 0.95), 4)
```

```
meanIntervalCoverage   predictionIntervalCoverage       target 
              0.4187                       0.9221       0.9500 
```

![](../assets/images/gam-glm-series-plots/5-ci-vs-pi.png)

Read the two coverage numbers against 0.95.

Say which interval your figure shows. 
A reader who sees a narrow ribbon through a scatter of points will assume it is about points.

## What the Simulation Does {#simulation}

Look at one covariate value to see the machinery in action.

```r
atDay <- data.frame(Time = 16,
                    Diet = factor("3", levels = levels(chick$Diet)))
set.seed(11)
oneSet <- predictiveDraws(chickGam, atDay, nsim = 4000)

round(c(fittedMean = unname(predict(chickGam, atDay, type = "response")),
        meanOfDraws = mean(oneSet),
        sdOfDraws = sd(oneSet),
        lower = unname(quantile(oneSet, 0.025)),
        upper = unname(quantile(oneSet, 0.975))), 2)
```

```
 fittedMean meanOfDraws   sdOfDraws       lower       upper 
     195.36      195.78       40.41      125.46      281.15 
```

![](../assets/images/gam-glm-series-plots/5-simulation-pi.png)

Four thousand chicks that day 16 on diet 3 could have produced. The histogram is right-skewed because the Gamma family is, so the interval is not centred on the fitted mean, and no formula had to be derived to find that out.

## Past the Edge of the Data {#extrapolation}

Part 4 ended on curves crossing regions with no data. Prediction is where that stops being a plotting concern.

```r
earlyChick <- subset(chick, Time <= 14)
earlyGlm <- glm(weight ~ Time * Diet, family = Gamma(link = "log"),
                data = earlyChick)
earlyGam <- gam(weight ~ Diet + s(Time, by = Diet, k = 6),
                family = Gamma(link = "log"), data = earlyChick,
                method = "REML")

extrapolationGrid <- expand.grid(
  Time = seq(0, 21, length.out = 150),
  Diet = factor(levels(chick$Diet), levels = levels(chick$Diet)))

beyond <- subset(extrapolationGrid, Time > 20.9)
data.frame(
  Diet = beyond$Diet,
  glmPrediction = predict(earlyGlm, beyond, type = "response"),
  gamPrediction = predict(earlyGam, beyond, type = "response"),
  observedMeanAtDay21 = as.vector(
    tapply(subset(chick, Time == 21)$weight,
           subset(chick, Time == 21)$Diet, mean)))
```


```
    Diet glmPrediction gamPrediction observedMeanAtDay21
150    1      222.0395      222.0184            177.7500
300    2      294.6640      257.2586            214.7000
450    3      355.5140      340.8124            270.3000
600    4      373.0674      265.4003            238.5556
```

![](../assets/images/gam-glm-series-plots/5-extrapolation.png)

Both models saw only the white region and both were asked about the grey one. The GLM extrapolates the way a straight line on the log scale has to. 
The GAM extrapolates according to whatever its basis does at the boundary,
which is not a statement about chicks at all.

Generally, a GLM extrapolates poorly, while a GAM extrapolates arbitrarily. 

# Part B: Out of Sample {#part-b}

## Two Ways to Split {#splitting}

Part 4 of the regression series split rows at random, and that was appropriate because the rows were independent.
These rows are not.

```r
set.seed(7)
rowSplit <- sample(nrow(chick), size = floor(0.7 * nrow(chick)))
chickSplit <- sample(levels(chick$Chick),
                     size = floor(0.7 * nlevels(chick$Chick)))

c(rowSplitTestChicksAlsoInTraining =
    length(intersect(unique(chick$Chick[-rowSplit]),
                     unique(chick$Chick[rowSplit]))),
  rowSplitTestChicks = length(unique(chick$Chick[-rowSplit])),
  chickSplitTestChicksAlsoInTraining =
    length(intersect(setdiff(levels(chick$Chick), chickSplit), chickSplit)),
  chickSplitTestChicks = nlevels(chick$Chick) - length(chickSplit))
```

```
  rowSplitTestChicksAlsoInTraining                 rowSplitTestChicks  
                                48                                 48  
chickSplitTestChicksAlsoInTraining                chickSplitTestChicks 
                                 0                                   15 
```

Count the chicks that appear on both sides of each split. Under the random row split, 
nearly every chick in the test set also has weighings in the training set. 
The model has seen that chick already. 
It saw it on day 8 and day 12, so we anticipate it would do well on that chick in day 12.

Splitting by chick may be more appropriate. 
A test chick contributes all of its weighings or none of them, 
so the question becomes "can this model predict a chick it has never seen", 
which is a more likely question in practice.

## What the Leak Costs {#the-leak}

```r
evaluateSplit <- function(trainIndex) {
  train <- chick[trainIndex, ]
  test <- chick[-trainIndex, ]
  fitGlm <- glm(weight ~ Time * Diet, family = Gamma(link = "log"),
                data = train)
  fitGam <- gam(weight ~ Diet + s(Time, by = Diet, k = 6),
                family = Gamma(link = "log"), data = train, method = "REML")
  data.frame(
    glmRmse = rmse(test$weight, predict(fitGlm, test, type = "response")),
    gamRmse = rmse(test$weight, predict(fitGam, test, type = "response")),
    glmMae = mae(test$weight, predict(fitGlm, test, type = "response")),
    gamMae = mae(test$weight, predict(fitGam, test, type = "response")))
}

byRow <- evaluateSplit(rowSplit)
byChick <- evaluateSplit(which(chick$Chick %in% chickSplit))
round(rbind(splitByRow = byRow, splitByChick = byChick), 3)
```

```
             glmRmse gamRmse glmMae gamMae
splitByRow    36.952  36.410 23.575 21.810
splitByChick  31.636  30.158 19.384 18.595
```

One split is one number, so repeat it.

```r
set.seed(21)
repetitions <- 30
splitResults <- do.call(rbind, lapply(seq_len(repetitions), function(i) {
  rows <- sample(nrow(chick), size = floor(0.7 * nrow(chick)))
  keep <- sample(levels(chick$Chick),
                 size = floor(0.7 * nlevels(chick$Chick)))
  rbind(
    data.frame(evaluateSplit(rows), split = "By row", replicate = i),
    data.frame(evaluateSplit(which(chick$Chick %in% keep)),
               split = "By chick", replicate = i))
}))

splitSummary <- aggregate(cbind(glmRmse, gamRmse, glmMae, gamMae) ~ split,
                          splitResults, FUN = mean)
splitSummary[, -1] <- round(splitSummary[, -1], 3)
splitSummary
```

```
     split glmRmse gamRmse glmMae gamMae
1 By chick  38.567  37.179 23.950 22.809
2   By row  35.404  34.397 22.155 21.035
```

![](../assets/images/gam-glm-series-plots/5-split-leak.png)

The spread also changes. Holding out entire chicks means the test set is 15 individual chicks
rather than 173 weighings, so the estimate is noisier. 

> This generalizes well beyond chicks. Repeated measures on a person, students within a school, plots within a field, readings from one sensor, days in a row. Whenever rows come in groups, split by group. The same holds for a time series, where the split has to respect the order rather than the grouping.

## Measures for a Continuous Outcome {#continuous-measures}

```r
trainChicks <- chick[chick$Chick %in% chickSplit, ]
testChicks <- chick[!chick$Chick %in% chickSplit, ]
heldGlm <- glm(weight ~ Time * Diet, family = Gamma(link = "log"),
               data = trainChicks)
heldGam <- gam(weight ~ Diet + s(Time, by = Diet, k = 6),
               family = Gamma(link = "log"), data = trainChicks,
               method = "REML")

glmPrediction <- predict(heldGlm, testChicks, type = "response")
gamPrediction <- predict(heldGam, testChicks, type = "response")
nullPrediction <- mean(trainChicks$weight)
round(data.frame(
  rmse = c(glm = rmse(testChicks$weight, glmPrediction),
           gam = rmse(testChicks$weight, gamPrediction),
           nullModel = rmse(testChicks$weight, nullPrediction)),
  mae = c(mae(testChicks$weight, glmPrediction),
          mae(testChicks$weight, gamPrediction),
          mae(testChicks$weight, nullPrediction)),
  rSquaredOutOfSample = c(
    1 - sum((testChicks$weight - glmPrediction)^2) /
      sum((testChicks$weight - nullPrediction)^2),
    1 - sum((testChicks$weight - gamPrediction)^2) /
      sum((testChicks$weight - nullPrediction)^2),
    0)), 4)
```

```
             rmse     mae rSquaredOutOfSample
glm       31.6364 19.3844              0.7857
gam       30.1576 18.5951              0.8052
nullModel 68.3373 55.9376              0.0000
```

![](../assets/images/gam-glm-series-plots/5-chick-fits.png)

Three measures you can report

**RMSE** squares the errors, so one badly missed chick counts for more than several small misses. It is in grams, which helps, and it is the measure that matches what least squares was minimizing for linear regression.

**MAE** is the average miss in grams with no squaring. Report If RMSE is much the larger of the two, a few observations are responsible for most of the error, and those are worth looking at.

**Out-of-sample $R^2$** compares the model against predicting the training mean. Unlike the $R^2$ from a fitted model it can go negative, which happens when the model does worse on new data than a flat line would. A negative value here is informative for that reason.

Both measures are on the response scale, in grams. You could compute them on the log scale instead and the ranking could change, because errors in small chicks would count for more. Say which scale you measured on.

# Part C: Measures That Match the Outcome {#part-c}

## A Binary Outcome {#binary}

`Pima.tr` and `Pima.te` in `MASS` come as a designated training set of 200 and test set of 332.

```r
data(Pima.tr)
data(Pima.te)

c(trainRows = nrow(Pima.tr), testRows = nrow(Pima.te),
  trainRate = round(mean(Pima.tr$type == "Yes"), 4),
  testRate = round(mean(Pima.te$type == "Yes"), 4))
```

```
trainRows  testRows trainRate  testRate 
 200.0000  332.0000    0.3400    0.3283 
```

```r
pimaGlm <- glm(type ~ npreg + glu + bp + skin + bmi + ped + age,
               family = binomial(link = "logit"), data = Pima.tr)
pimaGam <- gam(type ~ s(glu) + s(bmi) + s(age) + npreg + bp + skin + ped,
               family = binomial(link = "logit"), data = Pima.tr,
               method = "REML")

testOutcome <- as.numeric(Pima.te$type == "Yes")
glmProbability <- predict(pimaGlm, Pima.te, type = "response")
gamProbability <- predict(pimaGam, Pima.te, type = "response")

accuracy <- function(p, y, threshold = 0.5) mean((p > threshold) == (y == 1))
brier <- function(p, y) mean((p - y)^2)
logLoss <- function(p, y, eps = 1e-12) {
  p <- pmin(pmax(p, eps), 1 - eps)
  -mean(y * log(p) + (1 - y) * log(1 - p))
}
areaUnderCurve <- function(p, y) {
  cases <- p[y == 1]
  controls <- p[y == 0]
  mean(outer(cases, controls, ">") + 0.5 * outer(cases, controls, "=="))
}

noInformation <- max(mean(testOutcome), 1 - mean(testOutcome))
round(data.frame(
  accuracy = c(glm = accuracy(glmProbability, testOutcome),
               gam = accuracy(gamProbability, testOutcome),
               alwaysPredictNo = noInformation),
  auc = c(areaUnderCurve(glmProbability, testOutcome),
          areaUnderCurve(gamProbability, testOutcome), 0.5),
  brier = c(brier(glmProbability, testOutcome),
            brier(gamProbability, testOutcome),
            brier(rep(mean(Pima.tr$type == "Yes"), length(testOutcome)),
                  testOutcome)),
  logLoss = c(logLoss(glmProbability, testOutcome),
              logLoss(gamProbability, testOutcome),
              logLoss(rep(mean(Pima.tr$type == "Yes"), length(testOutcome)),
                      testOutcome))), 4)
```

```
                accuracy    auc  brier logLoss
glm               0.8012 0.8659 0.1393  0.4407
gam               0.7861 0.8509 0.1422  0.4585
alwaysPredictNo   0.6717 0.5000 0.2207  0.6333
```

The third row is considered a baseline, which we definitely want to try and perform better than it.
A model that always predicts "no" gets the no-information rate for free. 

We have a couple new measures that can be used to analyze slightly different things.

$$\text{Brier} = \frac{1}{n}\sum_{i=1}^{n}\left(p_i - y_i\right)^2 \qquad \text{log loss} = -\frac{1}{n}\sum_{i=1}^{n}\left[y_i \log p_i + (1-y_i)\log(1-p_i)\right]$$

**Accuracy** needs a threshold, throws the probabilities away, and is dominated by the common class. **AUC** is threshold-free and measures ranking only, so it is blind to whether the probabilities are correct. 
**The Brier score** is the mean squared error of the probabilities. 
**The log score** is the same idea as the Brier score, but with a harsher penalty, since a confident wrong prediction sends it toward infinity.

## Why Accuracy Is Not Enough {#proper-scores}

```r
overconfident <- plogis(qlogis(glmProbability) * 3)
round(c(accuracyOriginal = accuracy(glmProbability, testOutcome),
        accuracyOverconfident = accuracy(overconfident, testOutcome),
        aucOriginal = areaUnderCurve(glmProbability, testOutcome),
        aucOverconfident = areaUnderCurve(overconfident, testOutcome),
        brierOriginal = brier(glmProbability, testOutcome),
        brierOverconfident = brier(overconfident, testOutcome),
        logLossOriginal = logLoss(glmProbability, testOutcome),
        logLossOverconfident = logLoss(overconfident, testOutcome)), 4)
```

```
     accuracyOriginal accuracyOverconfident           aucOriginal      aucOverconfident         brierOriginal 
               0.8012                0.8012                0.8659                0.8659                0.1393 
   brierOverconfident       logLossOriginal  logLossOverconfident 
               0.1612                0.4407                0.6929 
```

Multiplying the log-odds by three pushes every probability toward 0 or 1 without changing the order of any two of them. 
The ranking is identical, so accuracy and AUC do not change. 
The probabilities are now overstated, so the Brier score and the log score pick up that information.

Read the four pairs. A model can rank perfectly and still mislead when it comes to the probabilities, 
and if anyone will act on a number like "a 30 percent chance", ranking scores may not be appropriate.

Which is what calibration measures.

```r
calibrationTable <- function(p, y, groups = 8) {
  cuts <- cut(p, quantile(p, probs = seq(0, 1, length.out = groups + 1)),
              include.lowest = TRUE)
  data.frame(predicted = tapply(p, cuts, mean),
             observed = tapply(y, cuts, mean),
             n = as.vector(table(cuts)))
}
round(calibrationTable(glmProbability, testOutcome), 4)
```

```
                 predicted observed  n
[0.00988,0.0482]    0.0320   0.0238 42
(0.0482,0.0964]     0.0701   0.0000 41
(0.0964,0.143]      0.1205   0.1190 42
(0.143,0.224]       0.1834   0.1463 41
(0.224,0.375]       0.2917   0.3902 41
(0.375,0.567]       0.4467   0.4286 42
(0.567,0.782]       0.6702   0.6829 41
(0.782,0.997]       0.8802   0.8333 42
```

![](../assets/images/gam-glm-series-plots/5-binary-roc-calibration.png)

Part 1 of this series built a calibration plot on the data the model was fitted to. 
On a test set it is has a bit more meaning for diagnostics. 

## The Threshold Is a Decision {#threshold}

Nothing in a fitted model knows what a mistake in an incorrect probability or prediction costs. 
Missing a case of diabetes and raising a false alarm might not be considered equal in terms of error, 
so we can use our domain knowledge to construct a ratio.

```r
thresholdTable <- function(p, y, costOfMiss = 5, costOfFalseAlarm = 1) {
  grid <- seq(0.02, 0.98, by = 0.01)
  do.call(rbind, lapply(grid, function(t) {
    predicted <- p > t
    misses <- sum(!predicted & y == 1)
    falseAlarms <- sum(predicted & y == 0)
    data.frame(threshold = t,
               sensitivity = sum(predicted & y == 1) / sum(y == 1),
               specificity = sum(!predicted & y == 0) / sum(y == 0),
               accuracy = mean(predicted == (y == 1)),
               expectedCost = (costOfMiss * misses +
                                 costOfFalseAlarm * falseAlarms) / length(y))
  }))
}
thresholds <- thresholdTable(glmProbability, testOutcome)

nearHalf <- which.min(abs(thresholds$threshold - 0.5))
round(c(bestAccuracyAt = thresholds$threshold[which.max(thresholds$accuracy)],
        bestAccuracy = max(thresholds$accuracy),
        lowestCostAt = thresholds$threshold[which.min(thresholds$expectedCost)],
        lowestCost = min(thresholds$expectedCost),
        costAtHalf = thresholds$expectedCost[nearHalf],
        sensitivityAtHalf = thresholds$sensitivity[nearHalf],
        sensitivityAtLowestCost =
          thresholds$sensitivity[which.min(thresholds$expectedCost)]), 4)
```

```
         bestAccuracyAt            bestAccuracy            lowestCostAt              lowestCost 
                 0.4300                  0.8042                  0.2000                  0.3735 
             costAtHalf       sensitivityAtHalf sensitivityAtLowestCost 
                 0.7169                  0.6055                  0.9174 
```

![](../assets/images/gam-glm-series-plots/5-threshold.png)

The threshold that minimizes cost sits below 0.5, and moving to it increases sensitivity 
at the cost of reducing specificity. Compare the last two numbers in that output above to see the tradeoff.

The 0.5 default is appropriate when the two mistakes cost the same and the classes are balanced. That is rarely the situation. 
Report the threshold you used and the reason you chose it.

## A Count Outcome {#count}

Back to the earthquakes, with the three models this series has built. 
Part 1 fitted a Poisson. 
Part 2 found a dispersion of 2.874 and offered the negative binomial. 
Part 3 found curvature and offered smooths. 
All three now face the same held-out data.

```r
data(quakes)
set.seed(5)
quakeTrainRows <- sample(nrow(quakes), size = floor(0.7 * nrow(quakes)))
quakeTrain <- quakes[quakeTrainRows, ]
quakeTest <- quakes[-quakeTrainRows, ]

countPoisson <- glm(stations ~ mag + depth, family = poisson(link = "log"),
                    data = quakeTrain)
countNegBin <- glm.nb(stations ~ mag + depth, data = quakeTrain)
countGam <- gam(stations ~ s(mag) + s(depth), family = nb(),
                data = quakeTrain, method = "REML")
```

For a count, the measure we add is the predictive log score, 
which asks how much probability the model assigned to what actually happened. 
Lower is better as we have written here.

$$\text{log score} = -\frac{1}{n}\sum_{i=1}^{n} \log f\!\left(y_i \mid \hat{\mu}_i, \hat{\phi}\right)$$

```r
poissonLogScore <- function(model, newdata, response) {
  mu <- predict(model, newdata, type = "response")
  -mean(dpois(response, mu, log = TRUE))
}
negBinLogScore <- function(model, newdata, response) {
  mu <- predict(model, newdata, type = "response")
  -mean(dnbinom(response, mu = mu, size = thetaOf(model), log = TRUE))
}

countScores <- data.frame(
  model = c("Poisson GLM", "Negative binomial GLM", "Negative binomial GAM"),
  rmse = c(rmse(quakeTest$stations,
                predict(countPoisson, quakeTest, type = "response")),
           rmse(quakeTest$stations,
                predict(countNegBin, quakeTest, type = "response")),
           rmse(quakeTest$stations,
                predict(countGam, quakeTest, type = "response"))),
  mae = c(mae(quakeTest$stations,
              predict(countPoisson, quakeTest, type = "response")),
          mae(quakeTest$stations,
              predict(countNegBin, quakeTest, type = "response")),
          mae(quakeTest$stations,
              predict(countGam, quakeTest, type = "response"))),
  logScore = c(poissonLogScore(countPoisson, quakeTest, quakeTest$stations),
               negBinLogScore(countNegBin, quakeTest, quakeTest$stations),
               negBinLogScore(countGam, quakeTest, quakeTest$stations)))
countScores[, -1] <- round(countScores[, -1], 4)
countScores
```

```
                  model   rmse    mae logScore
1           Poisson GLM 9.4611 7.1716   3.8436
2 Negative binomial GLM 9.3981 7.0975   3.5358
3 Negative binomial GAM 9.1602 6.9810   3.5243
```

![](../assets/images/gam-glm-series-plots/5-count-eval.png)

The point of putting RMSE next to the log score is that they can disagree, and when they do it is informative. 
RMSE and MAE look only at the fitted mean, so a Poisson and a negative binomial with the same mean 
structure score identically on them. The log score looks at the whole predicted distribution, 
so it notices that one of the two has the spread of the data modeled poorly.

A model can predict the mean well and the distribution poorly. 
If you only ever report RMSE you often miss out on this distinction.

## Interval Coverage {#coverage}

```r
set.seed(13)
coverageOf <- function(model) {
  interval <- predictiveInterval(predictiveDraws(model, quakeTest,
                                                 nsim = 1500))
  c(coverage = mean(quakeTest$stations >= interval$lower &
                      quakeTest$stations <= interval$upper),
    medianWidth = median(interval$upper - interval$lower))
}
coverageTable <- data.frame(
  model = c("Poisson GLM", "Negative binomial GLM", "Negative binomial GAM"),
  rbind(coverageOf(countPoisson), coverageOf(countNegBin),
        coverageOf(countGam)))
coverageTable[, -1] <- round(coverageTable[, -1], 4)
coverageTable
```

```
                  model coverage medianWidth
1           Poisson GLM   0.8067     20.2625
2 Negative binomial GLM   0.9633     33.0000
3 Negative binomial GAM   0.9500     31.0000
```

![](../assets/images/gam-glm-series-plots/5-count-coverage.png)

Compare each coverage against 0.95 and the widths against each other. 
A 95 percent interval that contains far fewer than 95 percent of the held-out counts is not conservative
may be indicative of a poor model, and Part 2 of this series discussed which model would likely have this behaviour.

Arguably, this diagnostic is one of the most important for today's session. 
Coverage works for any family through `predictiveDraws()`, and it catches the failure 
that every mean-based measure may miss.

## Which Measure, When {#measures-table}

| Outcome | Report | Also report | Watch out for |
|---|---|---|---|
| Continuous | RMSE and MAE, on a stated scale | Out-of-sample $R^2$ against the training mean | A big RMSE-to-MAE gap means a few observations own the error |
| Binary, probabilities wanted | Brier score, log score, calibration plot | AUC for ranking | Accuracy without the no-information rate beside it |
| Binary, a decision wanted | Sensitivity and specificity at a stated threshold | Expected cost at a stated cost ratio | The 0.5 default, which assumes equal costs |
| Count | Log score, and interval coverage | RMSE and MAE for the mean | RMSE alone cannot see an overdispersed model |
| Any | Prediction interval coverage | The width of those intervals | Coverage near 1 bought with useless width |

# YOU TRY! {#you-try}

Work through these for the next 15 minutes. Both datasets come with R and both appeared in earlier sessions.

```r
data(airquality)
air <- airquality[complete.cases(airquality), ]
data(quine)
```

**Part 1. Two intervals.** Fit `gam(Ozone ~ s(Temp) + s(Wind) + s(Solar.R), family = Gamma(link = "log"), data = air, method = "REML")`. Predict ozone for a warm still day, with a confidence interval for the mean and a prediction interval for the day itself.

**Part 2. Check the wide one.** Use `predictiveDraws()` to get prediction intervals for every row of `air`, and compute their coverage. Is it near 0.95?

**Part 3. Split it twice.** Split `air` at random, then split it by `Month`. Compare the test RMSE from each.

**Part 4. Which one is honest?** Name the dependence that makes one of those splits optimistic. This is the same problem as the chicks in a different costume.

**Part 5. Two count models.** Fit `glm(Days ~ Eth + Sex + Age + Lrn, family = poisson, data = quine)` and the `glm.nb()` version. Compare them by log score on a held-out third of the data.

**Part 6. Coverage.** Compare their 95 percent prediction interval coverage. Part 2 of this series measured `quine`'s dispersion, so you know which way this goes before you run it.

**Part 7. Does RMSE notice?** Compute RMSE for both models. Does it separate them as clearly as the log score did, and why not?

**Part 8. The recommendation.** Write one sentence saying which model you would report and on what basis, naming the measure you used.

# Next Time {#next-time}

**Part 6: Generalized Linear Mixed Effects Models.** Part B of today worked around a problem rather than solving it. The 578 chick weighings were never 578 independent observations, so we split by chick.
Splitting carefully keeps the evaluation leaves the model itself still assuming an independence it does not have, which costs us standard errors that are too small and a model that cannot say anything about an individual chick.

Next session adds random effects to everything we have built. The linear predictor gains a term that varies by group,

$$g(\mu_{ij}) = \beta_0 + \beta_1 x_{ij} + b_j, \qquad b_j \sim N\!\left(0, \sigma_b^2\right)$$

so each chick gets its own level while the diets keep a single shared effect. We separate fixed effects from random, work through what partial pooling does to a group with few observations, and fit these models two ways, through `lme4::glmer()` and through `mgcv::gam()` with `bs = "re"`, which is the same model written in the language of Part 3. We also look at how the structure of the data decides the specification, because a random intercept, a random slope, and a nested grouping are three different claims about where the dependence lives.

# References {#references}

**Prediction and simulation.**

- Gelman, A. and Hill, J. (2007). *Data Analysis Using Regression and Multilevel/Hierarchical Models*. Cambridge University Press. Chapter 7 for predictive simulation.
- Wood, S. N. (2017). *Generalized Additive Models: An Introduction with R*, 2nd edition. CRC Press. Prediction from a fitted GAM, and the `lpmatrix`.

**Splitting and validation.**

- Hastie, T., Tibshirani, R. and Friedman, J. (2009). *The Elements of Statistical Learning*, 2nd edition. Springer. Chapter 7.

**Scoring rules.**

- Brier, G. W. (1950). Verification of forecasts expressed in terms of probability. *Monthly Weather Review*, 78(1), 1-3.
- Gneiting, T. and Raftery, A. E. (2007). Strictly proper scoring rules, prediction, and estimation. *Journal of the American Statistical Association*, 102(477), 359-378. What "proper" means and why it matters.
- Czado, C., Gneiting, T. and Held, L. (2009). Predictive model assessment for count data. *Biometrics*, 65(4), 1254-1261. Scores and coverage for counts.
- Van Calster, B. and others (2019). Calibration, the Achilles heel of predictive analytics. *BMC Medicine*, 17, 230.

**Data.**

- Crowder, M. J. and Hand, D. J. (1990). *Analysis of Repeated Measures*. Chapman and Hall. The source of the chick weight data.
- Run `?ChickWeight`, `?Pima.tr`, `?quakes`, `?airquality` and `?quine` for the variable definitions.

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
