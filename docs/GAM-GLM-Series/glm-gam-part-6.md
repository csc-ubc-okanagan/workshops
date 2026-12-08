---
title: "GLMs and GAMs in R (Part 6): Generalized Linear Mixed Effects Models"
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

# GLMs and GAMs in R (Part 6): Generalized Linear Mixed Effects Models

<div class="ws-page">

  <aside class="ws-toc">
    <div class="ws-toc-title">On this page</div>
    <nav>
      <ul>
        <li><a href="#what-you-will-learn">What You Will Learn</a></li>
        <li><a href="#setup">Setup</a></li>
        <li><a href="#part-a">A. What the Grouping Costs</a></li>
        <li class="sub"><a href="#dependence">The evidence</a></li>
        <li class="sub"><a href="#three-approaches">Three things you can do</a></li>
        <li class="sub"><a href="#shrinkage">Shrinkage</a></li>
        <li class="sub"><a href="#standard-errors">The cost in standard errors</a></li>
        <li><a href="#part-b">B. Fitting and Reading a GLMM</a></li>
        <li class="sub"><a href="#glmer">glmer and its summary</a></li>
        <li class="sub"><a href="#variance-components">Variance components</a></li>
        <li class="sub"><a href="#icc">How much sits between groups</a></li>
        <li class="sub"><a href="#mgcv-equivalence">A random effect is a smooth</a></li>
        <li class="sub"><a href="#random-effects">The group estimates</a></li>
        <li><a href="#part-c">C. Specification and the Trap</a></li>
        <li class="sub"><a href="#slopes">Random slopes</a></li>
        <li class="sub"><a href="#specification-table">Which structure to write</a></li>
        <li class="sub"><a href="#marginal-conditional">Two different effects</a></li>
        <li class="sub"><a href="#prediction-levels">Predicting at two levels</a></li>
        <li class="sub"><a href="#glmm-diagnostics">Diagnostics and warnings</a></li>
        <li><a href="#you-try">YOU TRY!</a></li>
        <li><a href="#summary">So... what did we learn?</a></li>
        <li><a href="#where-it-ends">Where the Series Ends</a></li>
        <li><a href="#references">References</a></li>
      </ul>
    </nav>
  </aside>

  <div class="ws-body" markdown="1">

> Last session we split the chick data by chick rather than by row, 
because two weighings of one chick are not two independent observations. 
That left the model itself still assuming an independence it does not have. 
Today we put the dependence in the model. 
One term is added to the linear predictor, 
a level that varies by group and is drawn from a distribution rather 
than estimated freely. This change in modelling yields standard errors 
that are not too small, a way for us to say something about an individual group, 
and a model that still works on a group it has never seen.

## What You Will Learn {#what-you-will-learn}

By the end of this session you will be able to:

1. Show that observations are grouped, using the residuals of a model that ignored it.
2. Say what complete pooling, no pooling, and partial pooling each assume, and what each one cannot do.
3. Explain shrinkage, and predict which groups will be shrunk the most before you fit anything.
4. Fit a GLMM with `lme4::glmer()` and read every block of its summary.
5. Interpret a variance component, and compute how much variation sits between groups.
6. Fit the same model with `mgcv::gam()` and `bs = "re"`, and say why a random effect is a penalized smooth.
7. Choose between a random intercept, a random slope, crossed groupings, and nested ones.
8. Tell a conditional effect from a marginal one, and say why they differ under a nonlinear link.
9. Predict for a group you have seen and for one you have not, and know which interval is wider.
10. Read the warnings `glmer()` gives you, including what a singular fit means.

## Setup {#setup}

For today, we require the `lme4` package, which may require installation.

```r
packages <- c("ggplot2", "lme4")
toInstall <- packages[!(packages %in% installed.packages()[, "Package"])]
if (length(toInstall)) install.packages(toInstall)

library(ggplot2)
library(lme4)
library(mgcv)          
library(MASS)          
theme_set(theme_classic(base_size = 14))

dispersion <- function(model) sum(residuals(model, type = "pearson")^2) / df.residual(model)

chick <- ChickWeight
chick$Chick <- factor(as.character(chick$Chick))
chick$Diet <- factor(chick$Diet)
weighings <- table(chick$Chick)

c(rows = nrow(chick), chicks = nlevels(chick$Chick),
  fewestWeighings = min(weighings), mostWeighings = max(weighings),
  chicksWithFewerThanTwelve = sum(weighings < 12))
```

```
rows                    chicks           fewestWeighings 
 578                        50                         2 
mostWeighings chicksWithFewerThanTwelve 
  12                         5
```

Note the last two numbers. Not every chick was weighed twelve times, 
and the chicks with the fewest weighings are the ones Part A will have the most to say about.

> `mgcv` and `lme4` are not the only options. 
`glmmTMB` handles zero inflation, negative binomial random effect models, 
and more flexible covariance structures, and `brms` fits the same models 
with priors through Stan. Both read formulas in `lme4` syntax, so nothing 
below is wasted if you move to them.

# Part A: What the Grouping Costs {#part-a}

## The Evidence {#dependence}

Start with Part 5's model, which has no notion of a chick in it, 
and look at what its residuals know.

```r
pooled <- gam(weight ~ Diet + s(Time, by = Diet, k = 8),
              family = Gamma(link = "log"), data = chick, method = "REML")

chickResidual <- data.frame(
  Chick = chick$Chick, Diet = chick$Diet, Time = chick$Time,
  residual = residuals(pooled, type = "deviance"))
chickMeans <- aggregate(residual ~ Chick, chickResidual, FUN = mean)

round(c(
  sdOfAllResiduals = sd(chickResidual$residual),
  sdOfPerChickMeanResiduals = sd(chickMeans$residual),
  shareOfVarianceBetweenChicks =
    var(chickMeans$residual) / var(chickResidual$residual),
  chicksWhollyAboveOrBelowZero = sum(
    tapply(chickResidual$residual, chickResidual$Chick,
           function(r) all(r > 0) || all(r < 0)))), 4)
```

```
            sdOfAllResiduals    sdOfPerChickMeanResiduals shareOfVarianceBetweenChicks 
                      0.2050                       0.1580                       0.5941 
chicksWhollyAboveOrBelowZero 
                      8.0000 
```

![](../assets/images/gam-glm-series-plots/6-dependence.png)

The `chicksWhollyAboveOrBelowZero' deserves some thought. 
If the residuals were independent noise, a chick with twelve weighings 
would land on both sides of zero. Count how many chicks never do. 
A chick that is heavy on day 2 is heavy on day 20, 
and the model has no way to know that, 
so it treats the same information as new evidence twelve times over.

This is pseudo-replication. The model believes it has 578 observations. 
For the purpose of estimating a diet effect it has something closer to 50.

## Three Things You Can Do {#three-approaches}

**Complete pooling.** Ignore the grouping. One set of parameters for everybody, which is what Parts 1 to 5 of this series assumed.

**No pooling.** Give every group its own parameter, as a fixed effect.

**Partial pooling.** Give every group its own level, drawn from a distribution whose spread is estimated.

$$g(\mu_{ij}) = \beta_0 + \beta_1 x_{ij} + b_j, \qquad b_j \sim N\!\left(0, \sigma_b^2\right)$$

where $i$ indexes an observation within group $j$, and $Y_{ij} \mid b_j$ follows the family from Part 1 of this series. 
The $\beta$ terms are fixed effects, shared by everyone. 
The $b_j$ are random effects, and the thing being estimated about them is $\sigma_b$, 
not the individual values.

```r
noPooling <- glm(weight ~ Chick + Time, family = Gamma(link = "log"),
                 data = chick)
partial <- gam(weight ~ Diet + s(Time, by = Diet, k = 8) +
                 s(Chick, bs = "re"),
               family = Gamma(link = "log"), data = chick, method = "REML")

poolingTable <- data.frame(
  approach = c("complete pooling", "no pooling", "partial pooling"),
  parameters = c(sum(pooled$edf), length(coef(noPooling)),
                 sum(partial$edf)),
  canEstimateDietEffect = c(TRUE, FALSE, TRUE),
  canPredictANewChick = c(TRUE, FALSE, TRUE),
  AIC = c(AIC(pooled), AIC(noPooling), AIC(partial)))
poolingTable$parameters <- round(poolingTable$parameters, 2)
poolingTable$AIC <- round(poolingTable$AIC, 2)
poolingTable
```

```
          approach parameters canEstimateDietEffect canPredictANewChick     AIC
1 complete pooling      14.67                  TRUE                TRUE 5207.81
2       no pooling      51.00                 FALSE               FALSE 4992.46
3  partial pooling      59.12                  TRUE                TRUE 4815.69
```

The two `FALSE` entries are why no pooling might not be appropriate for this data.

**A parameter per group cannot establish any group-level predictor.** Every chick ate one diet for its whole life, so once each chick has its own intercept there is nothing left for `Diet` to explain. Any predictor measured at the group level is absorbed by group fixed effects, which rules the approach out whenever a group-level predictor is the thing you care about.

**A parameter per group says nothing about a new group.** There is no coefficient for a chick that was not in the data. Partial pooling has one, because it estimated a distribution rather than 50 separate numbers.

```r
gam.vcomp(partial)
```

```
                  std.dev       lower      upper
s(Time):Diet1 0.006593432 0.002417740 0.01798099
s(Time):Diet2 0.008942373 0.003555204 0.02249267
s(Time):Diet3 0.007984387 0.002966999 0.02148650
s(Time):Diet4 0.013617541 0.005883866 0.03151626
s(Chick)      0.158805614 0.127395451 0.19796015
scale         0.142651350 0.134238570 0.15159136

Rank: 6/6

All smooth components:
[1] 0.006593432 0.008942373 0.007984387 0.013617541 0.158805614
```

The table above reports the estimated standard deviations, 
including $\hat{\sigma}_b$ for the chick term.
It is one number in the model that describes the chicks as a population.

## Shrinkage {#shrinkage}

Partial pooling sits between the other two, and where it sits depends on how 
much data each group has. For a Gaussian response the estimated group effect is

$$\hat{b}_j = \underbrace{\frac{n_j \sigma_b^2}{n_j \sigma_b^2 + \sigma^2}}_{\text{between 0 and 1}} \left(\bar{y}_j - \hat{\mu}\right)$$

From the fraction above, we see that when $n_j$ is large it approaches 1 and 
the group keeps its own estimate, which means its approaching a no-pooling structure. 
When $n_j$ is small it approaches 0 and the group is pulled toward the overall mean, 
which is complete-pooling. Every group lands somewhere on that line without 
us needing to choose where.

```r
chickDiet <- tapply(as.character(chick$Diet), chick$Chick,
                    function(d) d[1])
levelGrid <- data.frame(
  Chick = factor(levels(chick$Chick), levels = levels(chick$Chick)),
  Time = 10,
  Diet = factor(chickDiet[levels(chick$Chick)],
                levels = levels(chick$Diet)))

levelFrame <- data.frame(
  Chick = levelGrid$Chick,
  Diet = levelGrid$Diet,
  weighings = as.vector(weighings[levels(chick$Chick)]),
  noPoolingLevel = predict(noPooling, levelGrid, type = "link"),
  partialLevel = predict(partial, levelGrid, type = "link"))
levelFrame$noPoolingLevel <- levelFrame$noPoolingLevel -
  mean(levelFrame$noPoolingLevel)
levelFrame$partialLevel <- levelFrame$partialLevel -
  mean(levelFrame$partialLevel)
levelFrame$pulledToward <- levelFrame$noPoolingLevel - levelFrame$partialLevel

pullTable <- aggregate(
  cbind(noPoolingLevel, partialLevel, pulledToward) ~ weighings,
  levelFrame, FUN = function(x) mean(abs(x)))
pullTable$chicks <- as.vector(table(levelFrame$weighings))
round(pullTable, 4)
```

```
  weighings noPoolingLevel partialLevel pulledToward chicks
1         2         0.2733       0.2814       0.0080      1
2         7         0.3503       0.3884       0.0381      1
3         8         0.2500       0.2979       0.0479      1
4        10         0.0451       0.0989       0.0538      1
5        11         0.1180       0.1517       0.0338      1
6        12         0.1505       0.1563       0.0251     45
```

![](../assets/images/gam-glm-series-plots/6-shrinkage.png)

In the plot above, each point represents a chick, 
its size is the number of times it was weighed, 
and the dashed line is where the two approaches would agree. 
Read the `pulledToward` column against the `weighings` column to see the pattern numerically.

![](../assets/images/gam-glm-series-plots/6-pooling.png)

Nine chicks, chosen as the three with the fewest weighings (first row), 
three in the middle (second row), and the three with the most (third row). 
The three approaches agree for a well-measured chick and disagree sharply 
for a barely-measured one, which is where no pooling will happily fit a 
trajectory through four points and partial pooling will not.

Shrinkage is not a compromise or a hedge. It is what minimizes expected 
error when the groups are a sample from a population.

## The Cost in Standard Errors {#standard-errors}

```r
pooledTable <- summary(pooled)$p.table
partialTable <- summary(partial)$p.table
seComparison <- data.frame(
  term = rownames(pooledTable),
  estimatePooled = pooledTable[, 1],
  sePooled = pooledTable[, 2],
  estimatePartial = partialTable[rownames(pooledTable), 1],
  sePartial = partialTable[rownames(pooledTable), 2])
seComparison$seRatio <- seComparison$sePartial / seComparison$sePooled
seComparison[, -1] <- round(seComparison[, -1], 4)
seComparison
```

```
                   term estimatePooled sePooled estimatePartial sePartial seRatio
(Intercept) (Intercept)         4.5354   0.0137          4.5044    0.0363  2.6542
Diet2             Diet2         0.1239   0.0230          0.1386    0.0626  2.7163
Diet3             Diet3         0.2333   0.0230          0.2553    0.0626  2.7163
Diet4             Diet4         0.2246   0.0231          0.2522    0.0626  2.7032
```

![](../assets/images/gam-glm-series-plots/6-se-comparison.png)

Read the `seRatio` column. The diet effects are estimated between chicks, 
so their standard errors were the ones we didn't trust. A model that thinks it 
has twelve times more information than it does will report them as smaller than they are.

Note which standard errors move and which do not. A within-chick effect is 
estimated from repeated measures on the same animal, and those represent many observations. 
A between-chick effect is not. Ignoring a grouping does not inflate every standard error equally. 
It inflates confidence in whatever varies between groups, which a lot of the time
is what we are wanting to analyze.

# Part B: Fitting and Reading a GLMM {#part-b}

## glmer and Its Summary {#glmer}

A count outcome, measured repeatedly. `epil` in `MASS` holds seizure counts for 
59 patients over four two-week periods, with a treatment and a baseline count.

```r
data(epil)
epil$subject <- factor(epil$subject)

c(rows = nrow(epil), patients = nlevels(epil$subject),
  periodsEach = nrow(epil) / nlevels(epil$subject))
round(summary(epil$y), 2)
```

```
       rows    patients periodsEach 
        236          59           4 
        
> round(summary(epil$y), 2)
   Min. 1st Qu.  Median    Mean 3rd Qu.    Max. 
   0.00    2.75    4.00    8.26    9.00  102.00 
```

```r
epilGlm <- glm(y ~ lbase + trt + lage, family = poisson(link = "log"),
               data = epil)
epilGlmer <- glmer(y ~ lbase + trt + lage + (1 | subject),
                   family = poisson(link = "log"), data = epil)
summary(epilGlmer)
```

```
Generalized linear mixed model fit by maximum likelihood (Laplace Approximation) ['glmerMod']
 Family: poisson  ( log )
Formula: y ~ lbase + trt + lage + (1 | subject)
   Data: epil

      AIC       BIC    logLik -2*log(L)  df.resid 
   1352.4    1369.7    -671.2    1342.4       231 

Scaled residuals: 
    Min      1Q  Median      3Q     Max 
-3.1355 -0.9184 -0.1131  0.5873  6.9441 

Random effects:
 Groups  Name        Variance Std.Dev.
 subject (Intercept) 0.2667   0.5164  
Number of obs: 236, groups:  subject, 59

Fixed effects:
             Estimate Std. Error z value Pr(>|z|)    
(Intercept)    1.7946     0.1072  16.748   <2e-16 ***
lbase          1.0280     0.1012  10.163   <2e-16 ***
trtprogabide  -0.3159     0.1506  -2.098   0.0359 *  
lage           0.3359     0.3428   0.980   0.3272    
---
Signif. codes:  0 ‘***’ 0.001 ‘**’ 0.01 ‘*’ 0.05 ‘.’ 0.1 ‘ ’ 1

Correlation of Fixed Effects:
            (Intr) lbase  trtprg
lbase       -0.044              
trtprogabid -0.712 -0.039       
lage        -0.095  0.173  0.125
```

The summary has blocks we have not seen before in this series.

**Random effects.** One row per grouping term, giving the estimated variance 
and standard deviation. This is the new parameter. For a Poisson or binomial 
fit there is no residual row, because the family fixes the scale, as Part 1 of this series pointed out.

**Number of obs, groups.** Read these together. 236 observations and 59 patients 
is roughly four per patient, which is how much information there is about each one.

**Fixed effects.** These read as in Parts 1 and 2 of this series, with one 
difference covered in Part C below. The test is a $z$ test. 
`lme4` deliberately reports no p-values for `lmer` fits, because the 
denominator degrees of freedom are not well defined, and for `glmer` 
the $z$ values are already asymptotic.

**Correlation of fixed effects.** The off-diagonal part of the Part 2 covariance matrix, 
printed when it is large enough to potentially be a significant effect.

## Variance Components {#variance-components}

```r
round(c(glmDispersion = dispersion(epilGlm),
        glmerDispersion = dispersion(epilGlmer),
        randomInterceptSd = as.numeric(sqrt(VarCorr(epilGlmer)$subject)),
        glmAIC = AIC(epilGlm), glmerAIC = AIC(epilGlmer)), 4)
```

```
    glmDispersion   glmerDispersion randomInterceptSd            glmAIC          glmerAIC 
           4.8127            1.6190            0.5164         1729.4071         1352.4110 
```

Compare the two dispersion statistics. Part 2 said overdispersion has causes we should diagnose, 
and that one of them is observations arriving in groups. Here is that case. 
The Poisson GLM has far more spread than a Poisson allows, and much of it is 
not extra randomness. Instead, it is patients differing from each other, which 
the random intercept now holds.

Check for grouping before thinking a negative binomial might be the right fix. 
Both will widen your intervals. Only one of them tells you where the variation came from, 
and only one of them lets you say something about an individual patient.

```r
epilComparison <- data.frame(
  term = names(coef(epilGlm)),
  estimateGlm = coef(epilGlm),
  seGlm = summary(epilGlm)$coefficients[, 2],
  estimateGlmer = fixef(epilGlmer),
  seGlmer = sqrt(diag(vcov(epilGlmer))))
epilComparison$seRatio <- epilComparison$seGlmer / epilComparison$seGlm
epilComparison[, -1] <- round(epilComparison[, -1], 4)
epilComparison
```

```
                     term estimateGlm  seGlm estimateGlmer seGlmer seRatio
(Intercept)   (Intercept)      1.7096 0.0408        1.7946  0.1072  2.6267
lbase               lbase      1.2252 0.0325        1.0280  0.1012  3.1102
trtprogabide trtprogabide     -0.0176 0.0482       -0.3159  0.1506  3.1253
lage                 lage      0.5878 0.1099        0.3359  0.3428  3.1187
```

## How Much Sits Between Groups {#icc}

The intraclass correlation is the share of the variation that is between groups 
rather than within them. For a Gaussian response is a nice formula.

$$\text{ICC} = \frac{\sigma_b^2}{\sigma_b^2 + \sigma^2}$$

For a logistic model there is no residual variance to use, so the convention 
is the variance of the latent logistic variable, $\pi^2/3$.

$$\text{ICC}_{\text{logit}} = \frac{\sigma_b^2}{\sigma_b^2 + \pi^2/3}$$

For a Poisson there is obvious answer, because the variance depends on the mean. 
However, the approximations may be reasonable.

```r
varianceBetween <- as.numeric(VarCorr(epilGlmer)$subject)
round(c(betweenPatientVariance = varianceBetween,
        latentScaleIccIfLogistic = varianceBetween /
          (varianceBetween + pi^2 / 3),
        approximatePoissonIcc = varianceBetween /
          (varianceBetween +
             log(1 + 1 / exp(fixef(epilGlmer)[1] + varianceBetween / 2)))), 4)
```

```
betweenPatientVariance          latentScaleIccIfLogistic approximatePoissonIcc.(Intercept) 
                0.2667                            0.0750                            0.6626 
```

`performance::icc()` implements the variants. Report which definition you used, because the numbers differ.

## A Random Effect Is a Smooth {#mgcv-equivalence}

Here is the connection that ties this session to Part 3 of this series. A random effect and a penalized smooth 
are the same construction seen from two directions.

A smooth is penalized by $\lambda \boldsymbol{\beta}^{\top}\mathbf{S}\boldsymbol{\beta}$, 
and a large $\lambda$ pulls the coefficients toward zero. A random effect assumes $b_j \sim N(0, \sigma_b^2)$, 
and a small $\sigma_b$ pulls the levels toward zero. They are similar, with

$$\lambda = \frac{\sigma^2}{\sigma_b^2}$$

so estimating a smoothing parameter and estimating a variance component are close to one-in-the-same. 

```r
epilGam <- gam(y ~ lbase + trt + lage + s(subject, bs = "re"),
               family = poisson(link = "log"), data = epil, method = "REML")

round(data.frame(
  glmer = as.vector(fixef(epilGlmer)),
  gam = as.vector(coef(epilGam)[1:4]),
  seGlmer = as.vector(sqrt(diag(vcov(epilGlmer)))),
  seGam = as.vector(summary(epilGam)$p.table[1:4, 2]),
  row.names = names(fixef(epilGlmer))), 4)
data.frame(c(glmerSd = sqrt(as.numeric(lme4::VarCorr(epilGlmer)$subject)),
        gamSd = gam.vcomp(epilGam, rescale = FALSE)[1],
        smoothingParameter = epilGam$sp,
        oneOverVariance = 1 / as.numeric(lme4::VarCorr(epilGlmer)$subject)))
```

```
               glmer     gam seGlmer  seGam
(Intercept)   1.7946  1.8148  0.1072 0.1114
lbase         1.0280  1.0128  0.1012 0.1052
trtprogabide -0.3159 -0.3146  0.1506 0.1562
lage          0.3359  0.3270  0.3428 0.3563

             glmerSd       all smoothingParameter oneOverVariance
s(subject) 0.5164214 0.5409061           3.417875        3.749657
```

Compare the last two numbers to see the smoothing parameter and the inverse variance side by side.

Which to use is a practical question. `lme4` is faster with many groups. `mgcv` lets you put a smooth and a random effect 
in the same model, which is the combination the hierarchical GAM literature is built on,
and it fits by the REML you already know.

## The Group Estimates {#random-effects}

$\sigma_b$ describes the population. The individual $b_j$ are also available, 
and they are predictions rather than parameters, which is why they are called BLUPs.

```r
patientEffects <- ranef(epilGlmer, condVar = TRUE)$subject
patientSd <- sqrt(as.vector(attr(patientEffects, "postVar")))
caterpillar <- data.frame(
  subject = rownames(patientEffects),
  estimate = patientEffects[, 1],
  se = patientSd)
caterpillar <- caterpillar[order(caterpillar$estimate), ]
caterpillar$rank <- seq_len(nrow(caterpillar))

round(rbind(head(caterpillar[, c("estimate", "se")], 3),
            tail(caterpillar[, c("estimate", "se")], 3)), 4)
round(c(sdOfEstimates = sd(caterpillar$estimate),
        estimatedPopulationSd =
          as.numeric(sqrt(VarCorr(epilGlmer)$subject))), 4)
```

```
   estimate     se
58  -1.0131 0.3640
16  -0.9631 0.2069
17  -0.7413 0.2825
10   1.0588 0.1747
35   1.0685 0.1164
56   1.0706 0.1404

sdOfEstimates estimatedPopulationSd 
       0.4669                0.5164 
```

![](../assets/images/gam-glm-series-plots/6-random-effects.png)

Compare the last two numbers. The spread of the estimated effects is smaller than 
the estimated population standard deviation, and that is shrinkage again rather than an inconsistency.
The estimates have shrunk, so their spread understates the spread of the thing they estimate.

# Part C: Specification and a Trap {#part-c}

## Random Slopes {#slopes}

Chicks do not just start at different weights. They also grow at different rates.

$$g(\mu_{ij}) = \underbrace{\beta_0 + b_{0j}}_{\text{its own level}} + \underbrace{\left(\beta_1 + b_{1j}\right)}_{\text{its own slope}} x_{ij}, \qquad \begin{pmatrix} b_{0j} \\ b_{1j} \end{pmatrix} \sim N\!\left(\mathbf{0}, \boldsymbol{\Sigma}\right)$$

```r
interceptOnly <- gam(weight ~ Diet + s(Time, by = Diet, k = 8) +
                       s(Chick, bs = "re"),
                     family = Gamma(link = "log"), data = chick,
                     method = "REML")
interceptSlope <- gam(weight ~ Diet + s(Time, by = Diet, k = 8) +
                        s(Chick, bs = "re") + s(Time, Chick, bs = "re"),
                      family = Gamma(link = "log"), data = chick,
                      method = "REML")

round(c(interceptOnlyAIC = AIC(interceptOnly),
        interceptSlopeAIC = AIC(interceptSlope),
        interceptOnlyEdf = sum(interceptOnly$edf),
        interceptSlopeEdf = sum(interceptSlope$edf)), 2)
gam.vcomp(interceptSlope)
```

```
interceptOnlyAIC interceptSlopeAIC  interceptOnlyEdf interceptSlopeEdf 
          4815.69           3998.00             59.12            101.38 

> gam.vcomp(interceptSlope)
Standard deviations and 0.95 confidence intervals:

                  std.dev       lower      upper
s(Time):Diet1 0.008191003 0.003866435 0.01735255
s(Time):Diet2 0.009300054 0.004245039 0.02037460
s(Time):Diet3 0.008152519 0.003523476 0.01886307
s(Time):Diet4 0.013532244 0.006654868 0.02751695
s(Chick)      0.069478083 0.053126027 0.09086326
s(Time,Chick) 0.019936991 0.016004288 0.02483607
scale         0.067947852 0.063675137 0.07250727

Rank: 7/7

All smooth components:
[1] 0.008191003 0.009300054 0.008152519 0.013532244 0.069478083 0.019936991
```

![](../assets/images/gam-glm-series-plots/6-slopes.png)

A random intercept shifts a chick's whole curve up or down. 
A random slope lets its curve steepen or flatten. 
Look at the chicks with few weighings to see where the two models disagree most, 
which is the same lesson as the shrinkage figure.

## How to write these models based on the R Package {#specification-table}

| `lme4` | `mgcv` | Assumptions |
|---|---|---|
| `(1 | g)` | `s(g, bs = "re")` | Each group has its own level, everyone shares one slope |
| `(1 + x | g)` | `s(g, bs = "re") + s(x, g, bs = "re")` | Each group has its own level and its own slope |
| `(0 + x | g)` | `s(x, g, bs = "re")` | Own slope, shared level. Not common. |
| `(1 | g1) + (1 | g2)` | `s(g1, bs = "re") + s(g2, bs = "re")` | Crossed. Two groupings that cut across each other |
| `(1 | g1/g2)` | create `g1:g2`, then two `re` terms | Nested. `g2` sits inside `g1` |

**Nesting is about the labels, not the syntax.** If every level of `g2` appears in one level of `g1` only, 
and the labels are unique, then `(1 | g2)` is already nested and `(1 | g1/g2)` is only needed when labels repeat across `g1`. 
For example, `Classroom 1` in every school is an example of a case where we'd have an issue, 
because `(1 | classroom)` would then pool all the first classrooms together.

**Fixed or random is a question about the groups, not about the variable.** Make it random when the levels are 
a sample from a population you want to generalize to, and when you want partial pooling 
and the ability to predict a new level. Make it fixed when the levels are the whole
population of interest, when there are few of them, or when the level itself 
is what we want to compare. Four our data, diets are fixed. Fifty chicks are random.

There is often a question about how much random structure to include. 
One side of the debate says keep it maximal, so that the random structure matches 
the design and the fixed-effect tests are reasonable. The other side says a structure the data 
cannot support leads to convergence failures and a loss of power. 
In practice, start from the design, simplify when the fit is singular, and say what you did (and why!).

## Two Different Effects {#marginal-conditional}

This is the part of GLMMs that is most often confused. It has no counterpart in a linear mixed model.

A fixed effect in a GLMM is **conditional**. It is the effect of $x$ for a given group, 
holding $b_j$ fixed. What is often confused is the fact that we often want the **marginal** effect,
which is the change in the average response across the population. Under a nonlinear link 
these are not the same, because the average of a set of curves is not the curve of the average.

Let's see what we mean by that.

```r
set.seed(4)
nGroups <- 60
perGroup <- 12
trueSigma <- 1.5
trueIntercept <- -0.5
trueSlope <- 1.2

simulated <- data.frame(
  group = factor(rep(seq_len(nGroups), each = perGroup)),
  x = rep(seq(-2, 2, length.out = perGroup), nGroups))
groupEffect <- rnorm(nGroups, 0, trueSigma)
simulated$eta <- trueIntercept + trueSlope * simulated$x +
  groupEffect[as.integer(simulated$group)]
simulated$y <- rbinom(nrow(simulated), 1, plogis(simulated$eta))

simMixed <- glmer(y ~ x + (1 | group), family = binomial, data = simulated)
simPlain <- glm(y ~ x, family = binomial, data = simulated)
estimatedSigma <- as.numeric(sqrt(VarCorr(simMixed)$group))

round(c(truth = trueSlope,
        conditionalFromGlmm = unname(fixef(simMixed)["x"]),
        marginalFromGlm = unname(coef(simPlain)["x"]),
        zegerApproximation = unname(fixef(simMixed)["x"]) /
          sqrt(1 + 0.346 * estimatedSigma^2),
        estimatedSigma = estimatedSigma,
        trueSigma = trueSigma), 4)
```

```
  truth conditionalFromGlmm     marginalFromGlm  zegerApproximation      estimatedSigma           trueSigma 
 1.2000              1.4322              1.0154              1.0479              1.5837              1.5000 
```

![](../assets/images/gam-glm-series-plots/6-marginal-conditional.png)

The truth was a slope of 1.2 and the data were generated from it. The GLMM recovers it. 
The plain GLM returns something smaller, and the figure shows why. Each thin line is one group's S-curve. 
Their average, the thick red line, is flatter than any of them, and the plain GLM lands on that average.

There is an approximation for how much flatter.

$$\beta_{\text{marginal}} \approx \frac{\beta_{\text{conditional}}}{\sqrt{1 + 0.346\,\sigma_b^2}}$$

Compare the third and fourth numbers in the output above. The attenuation grows with $\sigma_b$, 
and when $\sigma_b$ is near zero the two effects coincide.

Neither effect is wrong. They answer different questions. For example, a clinician asking what a treatment will do for 
this patient probably wants to know about the conditional effect. A health authority asking what it will do to the 
population rate might want the marginal effect. If you want the marginal effect, either convert, or average the 
model's predictions over the random effect distribution, or fit a model that estimates the marginal effect itself, 
which is what a GEE does.

And whichever you report, say which. An odds ratio from a `glmer` fit is a subject-specific odds ratio, 
and it is larger than the population-averaged one.

## Predicting at Two Levels {#prediction-levels}

Part 5's prediction tools now has an extra thing we need to consider. Include the group effect and you predict that group. 
Exclude it and you predict an average group.

```r
knownChick <- levels(chick$Chick)[1]
predictionGrid <- data.frame(
  Time = seq(0, 21, length.out = 150),
  Chick = factor(knownChick, levels = levels(chick$Chick)),
  Diet = factor(chickDiet[knownChick], levels = levels(chick$Diet)))

conditionalLink <- predict(interceptOnly, predictionGrid, type = "link",
                           se.fit = TRUE)
marginalLink <- predict(interceptOnly, predictionGrid, type = "link",
                        se.fit = TRUE, exclude = "s(Chick)")

atDays <- c(1, 50, 100, 150)
round(data.frame(
  Time = predictionGrid$Time[atDays],
  thisChick = exp(conditionalLink$fit[atDays]),
  averageChick = exp(marginalLink$fit[atDays]),
  thisChickSe = conditionalLink$se.fit[atDays],
  averageChickSe = marginalLink$se.fit[atDays]), 3)
```

```
      Time thisChick averageChick thisChickSe averageChickSe
1    0.000    44.425       41.567       0.046          0.043
50   6.906    76.426       71.510       0.042          0.039
100 13.953   125.647      117.565       0.042          0.039
150 21.000   180.700      169.076       0.045          0.043
```

![](../assets/images/gam-glm-series-plots/6-prediction-levels.png)

`exclude = "s(Chick)"` zeroes the random effect, which is `mgcv`'s version of `lme4`'s `re.form = NA`. 
The two curves differ by that chick's own level, and the points show which one tracks the chick.

Note which interval is wider and think about why. 
The average-chick curve carries only the uncertainty in the fixed effects. 
A genuine prediction for a chick that is not in the data would also have to 
carry $\sigma_b$, because an unseen chick is drawn from that distribution.

## Diagnostics and Warnings {#glmm-diagnostics}

```r
round(c(
  level1Dispersion = dispersion(epilGlmer),
  randomEffectMean = mean(ranef(epilGlmer)$subject[, 1]),
  randomEffectSd = sd(ranef(epilGlmer)$subject[, 1]),
  shapiroOnRandomEffects =
    shapiro.test(ranef(epilGlmer)$subject[, 1])$p.value), 4)
```

```
level1Dispersion       randomEffectMean         randomEffectSd shapiroOnRandomEffects 
          1.6190                 0.0183                 0.4669                 0.1848 
```

![](../assets/images/gam-glm-series-plots/6-diagnostics.png)

Three panels, because a GLMM has more than one level to check. 
Residuals against fitted values look for the same problems Part 2 described. 
The QQ plot of the group effects checks the normality assumption on $b_j$, which is an assumption. 
Residuals by group look for a group the model handles poorly.

Two warnings you will meet.

```r
isSingular(epilGlmer)
isSingular(simMixed)
```

```
> isSingular(epilGlmer)
[1] FALSE

> isSingular(simMixed)
[1] FALSE
```

A singular fit means a variance was estimated at zero or a correlation at plus or minus one. 
It does not mean the grouping is unimportant. It means the data cannot support the 
random structure you asked for, usually because there are too few groups or too few observations per group. 
Simplify the structure.

A convergence warning is not a result. Scale your continuous predictors first, 
since `glmer` may be sensitive to predictors on highly different scales, 
then try another optimizer through `glmerControl()`. If it persists, the structure is too complex for the data.

One more thing to know. `lme4` fits GLMMs by Laplace approximation, 
and the approximation is weakest when the counts or the number of trials per group are small. 
`nAGQ` can improve it but often takens a bit longer.

# YOU TRY! {#you-try}

Work through these for the next 15 minutes. Both datasets come with `lme4`.

```r
data(cbpp)        # 56 rows, 15 herds, binomial with a denominator
data(sleepstudy)  # 180 rows, 18 subjects, reaction time over 10 days
```

**Part 1. A binomial GLMM.** Fit `glmer(cbind(incidence, size - incidence) ~ period + (1 | herd), family = binomial, data = cbpp)`. How much of the variation sits between herds, on the latent scale?

**Part 2. The cost of ignoring it.** Fit the same model with `glm()` and no herd term. Which standard errors change, and in which direction?

**Part 3. Conditional or marginal?** Convert the period effects to odds ratios. Are they herd-specific or population-averaged, and which would a veterinarian want?

**Part 4. Convert them.** Apply the Zeger approximation to get the marginal odds ratios. How much smaller are they?

**Part 5. A random slope.** Fit `sleepstudy` with a random intercept only, then with `(Days | Subject)`. Compare by AIC and say in words what the slope term claims.

**Part 6. Shrinkage again.** Fit a separate regression per subject, then plot those slopes against the random-slope model's. Which subjects moved most?

**Part 7. The other interface.** Refit the `sleepstudy` model with `mgcv`, using `s(Subject, bs = "re")` and `s(Days, Subject, bs = "re")`. Do the variance components agree with `lme4`?

**Part 8. Two predictions.** Predict day 10 for subject 308, and for a subject not in the study. Which interval should be wider, and does your code actually make it so?


# Where the Series Ends {#where-it-ends}

Throughout this series, we tried to carry one idea all the way through. Part 1 took the linear model apart 
and replaced two pieces, a distribution to match the outcome and a link to give the linear predictor room to move. 
Part 2 was about saying what the resulting coefficients mean, on the scale a reader can interpret, with uncertainty 
that accounts for how it was estimated. Part 3 removed the straight line and put a penalized smooth in its place, 
where a basis supplies the flexibility and a penalty decides how much of it to use. 
Part 4 was about reading those curves without overclaiming. 
Part 5 turned the models outward, onto data they had not seen, with measures that match the outcome. 
Today added a term for the dependence that was there all along.

Each part relaxed one assumption and kept everything else. 
A linear model is a GLM with a normal distribution and an identity link. 
A GLM is a GAM whose smooths are all straight. 
A GAM is a GLMM whose random effects are all zero, and a random effect is a smooth with a particular penalty. 
There is one model in this series, written six ways.

Three directions you might choose to go from here.

**Hierarchical GAMs.** Smooths that vary by group. The Pedersen and others paper in the references is the place to start, 
and `bs = "fs"` is the term to look up.

**More flexible likelihoods.** `glmmTMB` for zero inflation, negative binomial random effect models, and more flexibility in covariance structures. 
`brms` for the same models with priors, which also gives you more honest intervals on variance components, 
something maximum likelihood struggles with when the number of groups is small.

**Marginal models.** A GEE estimates the population-averaged effect without a random effect at all, 
which might be the right tool when the marginal effect is the one you want and you do not care about individual groups.


# References {#references}

**Mixed models.**

- Laird, N. M. and Ware, J. H. (1982). Random-effects models for longitudinal data. *Biometrics*, 38(4), 963-974.
- Breslow, N. E. and Clayton, D. G. (1993). Approximate inference in generalized linear mixed models. *Journal of the American Statistical Association*, 88(421), 9-25. How these models are actually fitted.
- Gelman, A. and Hill, J. (2007). *Data Analysis Using Regression and Multilevel/Hierarchical Models*. Cambridge University Press. The clearest treatment of partial pooling anywhere.
- Bates, D., Mächler, M., Bolker, B. and Walker, S. (2015). Fitting linear mixed-effects models using `lme4`. *Journal of Statistical Software*, 67(1), 1-48.
- Bolker, B. M. and others (2009). Generalized linear mixed models, a practical guide for ecology and evolution. *Trends in Ecology and Evolution*, 24(3), 127-135. Short, practical, and honest about what goes wrong.

**Conditional against marginal.**

- Zeger, S. L., Liang, K.-Y. and Albert, P. S. (1988). Models for longitudinal data, a generalized estimating equation approach. *Biometrics*, 44(4), 1049-1060. The attenuation factor in Part C.
- Hubbard, A. E. and others (2010). To GEE or not to GEE, comparing population average and mixed models for estimating the associations between neighborhood risk factors and health. *Epidemiology*, 21(4), 467-474.

**Specification and variance explained.**

- Barr, D. J., Levy, R., Scheepers, C. and Tily, H. J. (2013). Random effects structure for confirmatory hypothesis testing, keep it maximal. *Journal of Memory and Language*, 68(3), 255-278.
- Matuschek, H., Kliegl, R., Vasishth, S., Baayen, H. and Bates, D. (2017). Balancing Type I error and power in linear mixed models. *Journal of Memory and Language*, 94, 305-315. The other side of that argument.
- Nakagawa, S. and Schielzeth, H. (2013). A general and simple method for obtaining $R^2$ from generalized linear mixed-effects models. *Methods in Ecology and Evolution*, 4(2), 133-142. Where the ICC variants come from.

**The mgcv connection.**

- Pedersen, E. J., Miller, D. L., Simpson, G. L. and Ross, N. (2019). Hierarchical generalized additive models in ecology, an introduction with `mgcv`. *PeerJ*, 7, e6876. Where to go next.

**Data.**

- Crowder, M. J. and Hand, D. J. (1990). *Analysis of Repeated Measures*. Chapman and Hall. The chick weight data.
- Thall, P. F. and Vail, S. C. (1990). Some covariance models for longitudinal count data with overdispersion. *Biometrics*, 46(3), 657-671. The seizure data.
- Run `?ChickWeight`, `?epil`, `?cbpp` and `?sleepstudy` for the variable definitions and original sources.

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
