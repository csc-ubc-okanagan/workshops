---
title: "Clustering and Classification in R (Part 1): Hierarchical Models"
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

<div class="ws-page">

  <aside class="ws-toc">
    <div class="ws-toc-title">On this page</div>
    <nav>
      <ul>
        <li><a href="#what-you-will-learn">What You Will Learn</a></li>
        <li><a href="#setup">Setup</a></li>
        <li><a href="#part-a">A. Grouping Without Labels</a></li>
        <li class="sub"><a href="#no-response">No response variable</a></li>
        <li class="sub"><a href="#dissimilarity">Dissimilarity is a choice</a></li>
        <li class="sub"><a href="#scaling">Scale decides the answer</a></li>
        <li><a href="#part-b">B. Building the Hierarchy</a></li>
        <li class="sub"><a href="#algorithm">The algorithm</a></li>
        <li class="sub"><a href="#linkage">Four definitions of distance</a></li>
        <li class="sub"><a href="#ward-d2">ward.D or ward.D2?</a></li>
        <li class="sub"><a href="#reading">Reading a dendrogram</a></li>
        <li class="sub"><a href="#cophenetic">How faithful is the tree?</a></li>
        <li class="sub"><a href="#shapes">Linkage is a shape assumption</a></li>
        <li class="sub"><a href="#inversions">Inversions</a></li>
        <li><a href="#part-c">C. Cutting the Tree</a></li>
        <li class="sub"><a href="#cutree">Cutting by k and by height</a></li>
        <li class="sub"><a href="#elbow">The elbow</a></li>
        <li class="sub"><a href="#silhouette">Silhouette</a></li>
        <li class="sub"><a href="#verdict">What the diagnostics said</a></li>
        <li class="sub"><a href="#profiles">Reading the clusters</a></li>
        <li class="sub"><a href="#comparing">Comparing two partitions</a></li>
        <li class="sub"><a href="#external">External labels</a></li>
        <li class="sub"><a href="#divisive">Divisive clustering</a></li>
        <li><a href="#you-try">YOU TRY!</a></li>
        <li><a href="#summary">So... what did we learn?</a></li>
        <li><a href="#references">References</a></li>
      </ul>
    </nav>
  </aside>

  <div class="ws-body" markdown="1">

# Clustering and Classification in R (Part 1): Hierarchical Models

> This is the first workshop in a six-part series. In our regression series 
there was always a response variable. You handed R a column of outcomes, 
and R found the predictors that explained it. Clustering has no such variable. 
Nothing tells us what the groups are, how many there should be, or whether any exist. 
What replaces the response is a pair of decisions you make before the algorithm runs:
how far apart two observations are, and what it means for groups to be different. 
If you change either decision, your groups will likely look different, even on the same data.
This workshop examines what these decisions may be, and what the resulting groups may look like.

## What You Will Learn {#what-you-will-learn}

By the end of this session you will be able to:

1. Say what separates a clustering problem from the regression and classification problems.
2. Write down a dissimilarity, build a distance matrix with `dist()`, and explain what standardizing the columns does.
3. Run the agglomerative algorithm by hand for the first few merges, and read `hclust()`'s merge table.
4. State the four common linkage rules as formulas, and predict which one will chain, which will split a long cluster, and which will balance sizes.
5. Read a dendrogram: what the heights mean, what the left-to-right order does not mean, and what a cut does.
6. Judge how well a tree represents the original distances using the cophenetic correlation.
7. Choose a number of clusters with the elbow, the silhouette, and the gaps between merge heights, and discuss why they disagree.
8. Compare two partitions with the adjusted Rand index, and explain why the unadjusted version is misleading.

## Setup {#setup}

We use `cluster` for `silhouette()`, `agnes()` and `diana()`, `mclust` for `adjustedRandIndex()`, and `maps` for one figure. The data ships with R.

```r
packages <- c("ggplot2", "cluster", "mclust", "maps", "patchwork")
toInstall <- packages[!(packages %in% installed.packages()[, "Package"])]
if (length(toInstall)) install.packages(toInstall)

library(ggplot2)
library(cluster)      
library(mclust)       
library(maps)        
library(patchwork)
theme_set(theme_classic(base_size = 14))

tol <- c(blue = "#4477AA", red = "#EE6677", green = "#228833",
         yellow = "#CCBB44", cyan = "#66CCEE", purple = "#AA3377",
         grey = "#BBBBBB")
```

# Part A: Grouping Without Labels {#part-a}

## No Response Variable {#no-response}

`state.x77` holds eight measurements on each of the 50 US states, collected around 1977. 
`state.region` holds a four-level geographic label for the same states, in the same row order. 
We will keep the label out of the analysis entirely and bring it back at the very end, 
because it is a useful thing to compare against.

```r
states <- as.data.frame(state.x77)
colnames(states) <- c("Population", "Income", "Illiteracy", "LifeExp",
                      "Murder", "HSGrad", "Frost", "Area")
region <- state.region

dim(states)
round(head(states, 4), 1)
table(region)
```

```
[1] 50  8

         Population Income Illiteracy LifeExp Murder HSGrad Frost   Area
Alabama        3615   3624        2.1    69.0   15.1   41.3    20  50708
Alaska          365   6315        1.5    69.3   11.3   66.7   152 566432
Arizona        2212   4530        1.8    70.6    7.8   58.1    15 113417
Arkansas       2110   3378        1.9    70.7   10.1   39.9    65  51945

region
    Northeast         South North Central          West 
            9            16            12            13 
```

Population is in thousands, income in dollars, illiteracy and high-school graduation in percent, 
life expectancy in years, murder in arrests per 100,000, frost in days below freezing, 
and area in square miles. Eight columns, eight different units. 

In regression, there is a right answer in the sense that there is a quantity being 
predicted and metrics telling us how far we were off on our predictions based on the model. 
With clustering, there is neither. The task is to split 50 states into groups of similar states, 
and "similar" may be ambiguous.

The brute-force version of the problem is completely unrealistic. 
The number of ways to split $n$ objects into $k$ non-empty groups is a 
Stirling number defined by

$$S(n,k) = \frac{1}{k!}\sum_{j=0}^{k}(-1)^{j}\binom{k}{j}(k-j)^{n}$$

For 50 states into two groups that is about $5.6 \times 10^{14}$. Into four groups it is
about $5.3 \times 10^{28}$. Obviously, this is no realistic, so every clustering method 
you encounter in this series is a heuristic that reasonably chooses the groupings
based on some criterion. Hierarchical clustering is usually the easiest to describe: 
merge the closest pair of observations, then repeat.

## Dissimilarity is a Choice {#dissimilarity}

Everything downstream reads from one object, the matrix of pairwise dissimilarities. 
For observations $\mathbf{x}_i$ and $\mathbf{x}_j$ with $p$ variables, the common choices are

$$d_{\text{euclidean}}(\mathbf{x}_i, \mathbf{x}_j) = \sqrt{\sum_{m=1}^{p}(x_{im} - x_{jm})^2}$$

$$d_{\text{manhattan}}(\mathbf{x}_i, \mathbf{x}_j) = \sum_{m=1}^{p}|x_{im} - x_{jm}|$$

both special cases of the Minkowski distance with $q = 2$ and $q = 1$,

$$d_{q}(\mathbf{x}_i, \mathbf{x}_j) = \left(\sum_{m=1}^{p}|x_{im} - x_{jm}|^{q}\right)^{1/q}$$

A fourth choice ignores magnitude altogether and compares shape,

$$d_{\text{correlation}}(\mathbf{x}_i, \mathbf{x}_j) = 1 - \text{cor}(\mathbf{x}_i, \mathbf{x}_j)$$


```r
pair <- states[c("Alabama", "Alaska"), ]
round(rbind(pair, difference = pair[1, ] - pair[2, ]), 1)

round(c(euclidean = sqrt(sum((pair[1, ] - pair[2, ])^2)),
        manhattan = sum(abs(pair[1, ] - pair[2, ])),
        distEuclidean = as.numeric(dist(pair)),
        distManhattan = as.numeric(dist(pair, method = "manhattan"))), 1)

c(observations = nrow(states),
  pairwiseDistances = nrow(states) * (nrow(states) - 1) / 2)
```

```
           Population Income Illiteracy LifeExp Murder HSGrad Frost    Area
Alabama          3615   3624        2.1    69.0   15.1   41.3    20   50708
Alaska            365   6315        1.5    69.3   11.3   66.7   152  566432
difference       3250  -2691        0.6    -0.3    3.8  -25.4  -132 -515724

    euclidean     manhattan distEuclidean distManhattan 
     515741.3      521827.1      515741.3      521827.1 

     observations pairwiseDistances 
               50              1225 
```

The hand calculation and `dist()` agree, but we won't ever do the hand calculation again. 
The distance object holds 1225 numbers, one per pair, and that is the entire input to
everything that follows for hierarchical data. We will not consult the original data again 
today.

## Scale Decides the Answer {#scaling}

Look at that Alabama-Alaska difference row. The two states differ by 515,724 square miles, 
3,250 thousand people, and 0.6 percentage points of illiteracy. 
Squaring those and adding them up is not a comparison of states. 
It is a comparison of land areas since these units of measurement dominate all others.

The contribution of a variable to a squared Euclidean distance is driven by its variance. 
So the share of the total each variable carries is the share of total variance it holds.

```r
rawVar <- apply(states, 2, var)
scaledVar <- apply(scale(states), 2, var)

scaleTable <- data.frame(
  sd = round(apply(states, 2, sd), 2),
  min = round(apply(states, 2, min), 1),
  max = round(apply(states, 2, max), 1),
  shareRaw = round(100 * rawVar / sum(rawVar), 2),
  shareScaled = round(100 * scaledVar / sum(scaledVar), 2))
scaleTable
```

```
                 sd    min      max shareRaw shareScaled
Population  4464.49  365.0  21198.0     0.27        12.5
Income       614.47 3098.0   6315.0     0.01        12.5
Illiteracy     0.61    0.5      2.8     0.00        12.5
LifeExp        1.34   68.0     73.6     0.00        12.5
Murder         3.69    1.4     15.1     0.00        12.5
HSGrad         8.08   37.8     67.3     0.00        12.5
Frost         51.98    0.0    188.0     0.00        12.5
Area       85327.30 1049.0 566432.0    99.72        12.5
```

Area carries 99.72 percent. Illiteracy, life expectancy, murder, and high-school graduation 
carry a share that rounds to zero at two decimal places. Whatever clusters come out of the 
raw data, they are a map of land area.

![](../assets/images/clustering-classification-plots/1-scale-problem.png)

Standardizing each column to mean 0 and standard deviation 1 gives every variable 
the same variance, and therefore the same 12.5 percent contribution in the distance.

```r
statesScaled <- scale(states)
dRaw <- dist(states)
dScaled <- dist(statesScaled)
```

The Alabama-Alaska pair shows what changed. On the raw scale, Area's share of 
the squared distance rounds to 100 percent. After standardizing, the same pair 
is 8.64 units apart, and the other variables are able to contribute more to the
distance calculation.

| Variable | Share of $d^2$, raw | Share of $d^2$, standardized |
|---|---|---|
| Population | 0.00% | 0.71% |
| Income | 0.00% | 25.69% |
| Illiteracy | 0.00% | 1.30% |
| LifeExp | 0.00% | 0.05% |
| Murder | 0.00% | 1.42% |
| HSGrad | 0.00% | 13.25% |
| Frost | 0.00% | 8.64% |
| Area | 100.00% | 48.94% |

Note that Area still carries the largest single share after standardizing, 
at 48.94 percent. That makes sense given the context, since Alaska really is an
outlier in area, by more than five standard deviations, and standardizing 
equalizes variances across the whole sample rather than fixing one unusual pair. 
Scaling solves the units problem. It does not solve the outlier problem, 
and Alaska will come back into the conversation later.

Here is the same linkage run on both versions of the data.

![](../assets/images/clustering-classification-plots/1-dendrogram-raw-vs-scaled.png)

```r
table(cutree(hclust(dRaw, method = "complete"), 4))
split(rownames(states), cutree(hclust(dRaw, method = "complete"), 4))[2:4]
```

```
 1  2  3  4 
40  1  8  1 

$`2`
[1] "Alaska"

$`3`
[1] "Arizona"    "California" "Colorado"   "Montana"    "Nevada"    
[6] "New Mexico" "Oregon"     "Wyoming"   

$`4`
[1] "Texas"
```

Above is the clustering results for the unscaled data. Forty states in one group, Alaska alone, Texas alone, and the eight large western states. 
The algorithm worked. It answered the question, which was "which states have similar land areas", and that was not the question anyone meant. 
The moral is to standardize unless you have a specific reason not to.

Everything below uses `dScaled`.

# Part B: Building the Hierarchy {#part-b}

## The Algorithm {#algorithm}

Agglomerative hierarchical clustering is four lines of pseudocode.

1. Start with $n$ clusters, one per observation.
2. Find the two closest clusters and merge them. Record the distance at which they merged.
3. Update the distances between the new cluster and all the others.
4. Repeat until one cluster remains.

For $n = 50$ this performs 49 merges, and the record of those merges, with their heights, 
is the output. Nothing about the number of clusters was decided. 
That choice is made afterwards, by cutting.

Step 3 is where all the modelling happens. After the first merge you no longer have points, 
you have a set and a point, and the distance between a set and a point is not defined by $d$. 
You have to define it.

## Four Definitions of Distance Between Groups {#linkage}

Let $A$ and $B$ be two clusters. Linkages are used in hierarchical clustering
to determine how we define distance between groups, and how groups are merged.

**Single linkage**, the distance between the closest pair across the two groups.

$$D(A,B) = \min_{i \in A,\, j \in B} d(\mathbf{x}_i, \mathbf{x}_j)$$

**Complete linkage**, the distance between the furthest pair.

$$D(A,B) = \max_{i \in A,\, j \in B} d(\mathbf{x}_i, \mathbf{x}_j)$$

**Average linkage**, the mean over all cross-pairs.

$$D(A,B) = \frac{1}{|A||B|}\sum_{i \in A}\sum_{j \in B} d(\mathbf{x}_i, \mathbf{x}_j)$$

**Ward's method**, which does not ask about distance at all. It asks which merge 
increases the total within-cluster sum of squares by the least. 
Writing $\bar{\mathbf{x}}_A$ for the centroid (average of each variable in the cluster) of $A$,

$$\text{ESS}(A) = \sum_{i \in A}\|\mathbf{x}_i - \bar{\mathbf{x}}_A\|^2, \qquad \Delta(A,B) = \text{ESS}(A \cup B) - \text{ESS}(A) - \text{ESS}(B)$$

which has the closed form

$$\Delta(A,B) = \frac{|A|\,|B|}{|A| + |B|}\,\|\bar{\mathbf{x}}_A - \bar{\mathbf{x}}_B\|^2$$

So, Ward's method, in essense, is the squared distance between centroids, weighted 
by a term that grows with both cluster sizes. Merging two large clusters is penalized 
more than merging two small ones, which is why Ward's method tends to return groups 
of comparable size.

All four linkages, and several others, are special cases of one update rule. 
After merging $A$ and $B$, the distance to any remaining cluster $C$ is

$$D(A \cup B, C) = \alpha_A D(A,C) + \alpha_B D(B,C) + \beta D(A,B) + \gamma\,|D(A,C) - D(B,C)|$$

Single linkage is $\alpha_A = \alpha_B = \tfrac{1}{2}$, $\beta = 0$, $\gamma = -\tfrac{1}{2}$. Complete linkage flips $\gamma$ to $+\tfrac{1}{2}$. 
This is the Lance-Williams formula, and it is why `hclust()` runs in the same code 
path for every method you pass it.

```r
hcSingle <- hclust(dScaled, method = "single")
hcComplete <- hclust(dScaled, method = "complete")
hcAverage <- hclust(dScaled, method = "average")
hcWard <- hclust(dScaled, method = "ward.D2")
```

## ward.D or ward.D2? {#ward-d2}

R offers both and they have slightly different interpretation. 
`ward.D2` squares the distances before applying the Lance-Williams 
update and takes the square root afterwards, which implements the 
criterion Ward actually described. `ward.D` applies the update to the distances 
as given, which implements Ward's criterion only if you hand it squared Euclidean 
distances to begin with. Passing an ordinary `dist()` object to `ward.D` 
produces a tree.

Use `ward.D2` with a plain distance object. Murtagh and Legendre (2014) discusses
and justifies this choice.

## Reading a Dendrogram {#reading}

The merge record is what `hclust()` returns. Negative entries are original 
observations, positive entries are clusters formed at that earlier step.

```r
mergeTable <- function(hc, rows = 6) {
  labelOf <- function(i) if (i < 0) rownames(states)[-i] else paste0("cluster ", i)
  data.frame(
    step = seq_len(rows),
    joined = apply(hc$merge[seq_len(rows), , drop = FALSE], 1,
                   function(r) paste(labelOf(r[1]), "+", labelOf(r[2]))),
    height = round(hc$height[seq_len(rows)], 3))
}
mergeTable(hcComplete)
```

```
  step                joined height
1    1       Iowa + Nebraska  0.489
2    2  Kentucky + Tennessee  0.707
3    3   Ohio + Pennsylvania  0.745
4    4 Minnesota + Wisconsin  0.777
5    5   Oregon + Washington  0.805
6    6   Illinois + Michigan  0.858
```

Run `mergeTable(hcWard)` and you get the same six rows, to three decimals. 
Why? While every cluster is a single point to start, all four linkage rules 
reduce to $d$ itself. The minimum, maximum, and mean of a set containing one 
pair are the same number. Linkage only starts to matter once a cluster has more than one observation.

For these data the methods first diverge at step 13. 
By step 14, complete linkage is joining two existing clusters while Ward is 
still pairing up states.

```
-- complete, steps 14:18 --
  step                     joined height
1   14      cluster 4 + cluster 7  1.255
2   15               Idaho + Utah  1.283
3   16        Delaware + Maryland  1.326
4   17          Maine + cluster 8  1.333
5   18 Massachusetts + New Jersey  1.432

-- ward, steps 14:18 --
  step                     joined height
1   14          Alabama + Georgia  1.244
2   15               Idaho + Utah  1.283
3   16        Delaware + Maryland  1.326
4   17          Maine + cluster 8  1.399
5   18 Massachusetts + New Jersey  1.432
```

The dendrogram draws each merge as a horizontal bar at the height it occurred.

![](../assets/images/clustering-classification-plots/1-anatomy.png)

Three things of note from the figure.

**The vertical axis is the merge height.** Two states joined by a low bar were joined early and are similar. 
The eleven states on the left join each other below height 5 and do not join anything else 
until 15.8.

**The horizontal order carries none.** Each internal node can swap its two children 
without changing the tree, so a dendrogram on $n$ leaves has $2^{n-1}$ valid 
left-to-right orderings. For 50 states that is about $5.6 \times 10^{14}$ 
pictures of the same object. Two leaves standing next to each other are not necessarily similar.
Look up to where they join instead.

**A horizontal cut defines a partition.** The dashed line at 8.51 crosses four vertical branches, 
so it produces four clusters. Slide it up and you get fewer, down and you get more.

The height scales differ by method, so never compare them across panels.

```r
round(sapply(list(single = hcSingle, complete = hcComplete,
                  average = hcAverage, ward = hcWard),
             function(h) c(first = min(h$height), last = max(h$height))), 3)
```

```
      single complete average   ward
first  0.489    0.489   0.489  0.489
last   5.957    9.039   7.676 15.789
```

Same data, final merge heights from 5.957 to 15.789. The first merge is 0.489 in every case, 
for the reason given above.

![](../assets/images/clustering-classification-plots/1-linkage-four.png)

```r
sizeTable
```

```
          single complete average ward
cluster 1     47       11      11   11
cluster 2      1        1       1    1
cluster 3      1       20      35   18
cluster 4      1       18       3   20
```

Single linkage at $k = 4$ returns 47 states and three singletons. 
This is called **chaining**. Because single linkage only needs one close pair to merge 
two groups, a trail of intermediate observations will merge separate regions together, 
and the only things it can isolate are points with no near neighbour at all. 
Complete and Ward give a bit more balanced splits. Average linkage sits somewhere in the middle, 
with cluster sizes at 11 / 1 / 35 / 3.

## How Faithful Is the Tree? {#cophenetic}

A dendrogram is a compression. It takes 1225 pairwise distances and represents 
them with 49 merge heights. The **cophenetic distance** between two observations 
is the height at which they first end up in the same cluster, and comparing 
those to the original distances tells you how much the tree distorted.

$$r_{\text{coph}} = \text{cor}\big(d(\mathbf{x}_i,\mathbf{x}_j),\ d_{\text{coph}}(i,j)\big)$$

```r
round(sapply(list(single = hcSingle, complete = hcComplete,
                  average = hcAverage, ward = hcWard),
             function(h) cor(dScaled, cophenetic(h))), 3)
```

```
  single complete  average     ward 
   0.685    0.701    0.856    0.597 
```

![](../assets/images/clustering-classification-plots/1-cophenetic.png)

Average linkage is the largest at 0.856 and Ward is the lowest at 0.597. 
Neither result is a surprise. Average linkage merges on the mean cross-pair 
distance, which is close to what the cophenetic correlation measures,
so it is being scored on something near its own objective. 
Ward is not optimizing distance reproduction at all, it is optimizing variance.

So it appears that the tree that best represents the distance matrix is not the 
tree that gives the most useful clusters. Cophenetic correlation answers 
"is this dendrogram an useful summary of $d$", which is a different question 
from "are these good groups". 

## Linkage Is a Shape Assumption {#shapes}

The real dataset cannot show you what each linkage believes a cluster looks like, 
because we have no ground truth (response variable) there. However,
when we do have access to ground truth labels, we can see how well the 
methodology did in capturing the true clusters.

```r
set.seed(2026)
ringPoints <- function(n, radius, noise) {
  angle <- runif(n, 0, 2 * pi)
  cbind(radius * cos(angle) + rnorm(n, 0, noise),
        radius * sin(angle) + rnorm(n, 0, noise))
}
rings <- rbind(ringPoints(120, 1, 0.09), ringPoints(220, 3, 0.09))
ringTruth <- rep(1:2, c(120, 220))

blobs <- rbind(cbind(rnorm(70, -2.6, 0.55), rnorm(70, 0, 0.55)),
               cbind(rnorm(70,  2.6, 0.55), rnorm(70, 0, 0.55)),
               cbind(seq(-1.9, 1.9, length.out = 16), rnorm(16, 0, 0.06)))
```

![](../assets/images/clustering-classification-plots/1-linkage-shapes.png)

```r
round(c(ringSingle = adjustedRandIndex(ringTruth, ringFit$single),
        ringComplete = adjustedRandIndex(ringTruth, ringFit$complete),
        ringWard = adjustedRandIndex(ringTruth, ringFit$ward)), 3)

table(bridgeSingle = blobFit$single)
table(bridgeWard = blobFit$ward)
```

```
  ringSingle ringComplete     ringWard 
       1.000       -0.036        0.182 

bridgeSingle
  1   2 
152   4 

bridgeWard
 1  2 
74 82 
```

Top row, two concentric rings. Single linkage recovers them perfectly, scoring 1.000. 
Complete linkage scores $-0.036$, which is worse than random guessing, and Ward manages 0.182. 
Both of them slice the picture down the middle, because a ring is not compact 
and compactness is what these methods are looking for.

Bottom row, two circular regions joined by a thin bridge of 16 points. Now single linkage 
walks the bridge and merges everything, returning 152 points in one cluster and 
4 stragglers in the other. Complete and Ward split the circular regions cleanly and divide
the bridge between them.

Neither linkage is correct. Single linkage assumes clusters are connected regions 
and will follow any path of near neighbours, which makes it the tool for 
elongated or curved structure and not very useful in the presence of noise between groups. 
Complete and Ward assume clusters are compact circular regions and enforce that
whether or not the data agrees. You are choosing an assumption.

> This is why Part 6 of this series exists. Density-based methods keep single 
linkage's ability to find irregular shapes while avoiding chaining through sparse regions.

## Inversions {#inversions}

Three of the methods we have used, plus average linkage, guarantee that merge heights 
never decrease as you go up the tree. Centroid and median linkage do not. 
Put three points at the corners of an equilateral triangle:

```r
triangle <- rbind(A = c(0, 0), B = c(1, 0), C = c(0.5, sqrt(3) / 2))
dTriangle <- dist(triangle)
round(dTriangle, 3)

hcCentroid <- hclust(dTriangle^2, method = "centroid")
round(sqrt(hcCentroid$height), 3)
all(diff(hcCentroid$height) >= 0)
```

```
  A B
B 1  
C 1 1

[1] 1.000 0.866

[1] FALSE
```

A and B merge at distance 1. Their centroid sits at the midpoint of the base, which is 0.866 from C, so the second merge happens *lower* than the first. 
The dendrogram crosses over itself and the picture stops being readable as a hierarchy. 
Note also the `^2`: `hclust` expects squared Euclidean distances for `centroid` and `median`,
which is the same as `ward.D`.

# Part C: Cutting the Tree {#part-c}

## Cutting by k and by Height {#cutree}

The hierarchy is not a clustering. Cutting the dendogram produces the clusters

```r
clusters4 <- cutree(hcWard, k = 4)
table(clusters4)
head(clusters4, 8)
identical(cutree(hcWard, h = cutHeight), clusters4)
```

```
clusters4
 1  2  3  4 
11  1 18 20 

    Alabama      Alaska     Arizona    Arkansas  California    Colorado 
          1           2           3           1           3           4 
Connecticut    Delaware 
          4           3 

[1] TRUE
```

`cutree()` takes either a number of clusters or a height, and the two routes
agree when they describe the same horizontal line. Cluster labels are arbitrary 
integers assigned in order of first appearance, so cluster 1 means 
"whichever group Alabama is in" and carries no further meaning.
Never compare cluster numbers across two runs as though they were the same thing.

The remaining question is what $k$ should be. There is no known number of clusters
when it comes to clustering, so we rely on heuristics to choose the best number of 
cluster $k$. There are many heuristics and oftentimes they disagree. Below we discuss
three heuristics that disagree with each other, but provide a good discussion.

## The Elbow {#elbow}

Total within-cluster sum of squares,

$$\text{WSS}(k) = \sum_{j=1}^{k}\sum_{i \in C_j} \|\mathbf{x}_i - \bar{\mathbf{x}}_{C_j}\|^2$$

falls as $k$ rises, hitting zero when every point is its own cluster. 
The number itself is therefore meaningless, and what you look for is the 
$k$ after which the decrease begins to plateau.

```r
withinSS <- function(X, clusters) {
  sum(sapply(unique(clusters), function(k) {
    block <- X[clusters == k, , drop = FALSE]
    sum(sweep(block, 2, colMeans(block))^2)
  }))
}
round(wssTable, 1)
```

```
  k single complete average  ward
1 1  392.0    392.0   392.0 392.0
2 2  340.7    340.7   340.7 267.4
3 3  324.7    217.8   300.4 211.3
4 4  311.7    161.0   172.5 163.1
5 5  288.7    134.8   159.7 137.1
6 6  282.1    123.2   149.2 118.1
7 7  276.1    111.5   140.9 103.7
8 8  263.4     98.1   104.2  93.3
```

> `drop = FALSE` is important.A cluster with one member would otherwise 
collapse from a matrix to a vector, `colMeans()` would fail, and the 
function would error on a solution containing a singleton. We are about to produce one.

```r
round(data.frame(k = kVals[-1], wardDrop = -diff(wssTable$ward),
                 wardShare = -diff(wssTable$ward) / wssTable$ward[1]), 3)
```

```
  k wardDrop wardShare
1 2  124.649     0.318
2 3   56.101     0.143
3 4   48.115     0.123
4 5   26.047     0.066
5 6   18.949     0.048
6 7   14.433     0.037
7 8   10.441     0.027
```

Going to two clusters buys 31.8 percent of the total. The third and fourth 
buy 14.3 and 12.3. The fifth buys 6.6, half of what the fourth did. O
n this reading the elbow is at $k = 4$.

Notice single linkage's column, flat from 392.0 down to 263.4 across eight clusters.
It is removing one isolated state at a time, which barely reduces a sum of squares. 
The elbow method cannot capture a method that does not produce compact clusters.

## Silhouette {#silhouette}

The silhouette asks, for each observation, whether it is in the right cluster. 
Let $a(i)$ be the mean distance from $i$ to the other members of its own cluster, 
and $b(i)$ the mean distance to the members of the nearest *other* cluster:

$$a(i) = \frac{1}{|C_i| - 1}\sum_{j \in C_i,\, j \neq i} d(i,j), \qquad b(i) = \min_{C \neq C_i} \frac{1}{|C|}\sum_{j \in C} d(i,j)$$

$$s(i) = \frac{b(i) - a(i)}{\max\{a(i),\, b(i)\}}$$

The value lies in $[-1, 1]$. Near 1, the observation is much closer to its own
cluster than to the next one. Near 0, it sits on a boundary. Below 0, it is on 
average closer to a cluster it was not assigned to. By convention $s(i) = 0$ 
for a cluster of size one, since $a(i)$ is undefined.

Worked for one state, under the Ward $k = 4$ solution:

```
state: Mississippi, cluster 1 
a(i) = 2.103 
cluster2 cluster3 cluster4 
   9.039    5.037    6.005 
b(i) = 5.037  s(i) = 0.582 
silhouette() says: 0.582 
```

Mississippi averages 2.103 from the other ten members of its cluster, and the 
closest competing group averages 5.037 away, giving $s = (5.037 - 2.103)/5.037 = 0.582$. 
Averaging $s(i)$ over all observations gives one number per $k$.

![](../assets/images/clustering-classification-plots/1-diagnostics.png)

```r
round(silTable, 3)
bestK
```

```
  k single complete average  ward
1 2  0.530    0.530   0.530 0.341
2 3  0.232    0.357   0.291 0.269
3 4  0.118    0.279   0.378 0.274
4 5  0.125    0.264   0.321 0.264
5 6  0.012    0.259   0.272 0.267
6 7 -0.016    0.249   0.252 0.262
7 8 -0.033    0.251   0.257 0.238

  single complete  average     ward 
       2        2        2        2 
```

Every linkage peaks at $k = 2$. Single linkage goes negative by $k = 7$, 
which says its clusters are worse than no clusters at all.

The mean hides the distribution, so plot the individual values.

![](../assets/images/clustering-classification-plots/1-silhouette-plot.png)

```r
round(summary(silWard)$clus.avg.widths, 3)
sum(silWard[, 3] < 0)
rownames(states)[silWard[, 3] < 0]
```

```
    1     2     3     4 
0.487 0.000 0.066 0.358 

[1] 7

[1] "Delaware"   "Indiana"    "New Jersey" "Oklahoma"   "Oregon"    
[6] "Texas"      "Washington"
```

Cluster 1 has a reasonable silhoutte score 0.487 and cluster 4 is reasonable as well at 0.358. 
Cluster 2 is Alaska on its own, scoring 0 by convention. Cluster 3 averages 0.066, 
which is to say it is barely a cluster, its members are nearly as close to other groups 
as to each other, and five of the seven states with negative silhoutte scores are in 
this cluster.

## What the Diagnostics Said {#verdict}

| Heuristic | Answer | What it rests on |
|---|---|---|
| Largest gap between merge heights | $k = 2$ | 15.789 to 10.593, a gap of 5.197; next largest is 9.810 to 7.218 at 2.592, giving $k = 4$ |
| Elbow in WSS | $k = 4$ | drops of 31.8%, 14.3%, 12.3%, then 6.6% |
| Mean silhouette | $k = 2$ | 0.341 at $k = 2$, 0.274 at $k = 4$ |

Two of the three say two clusters. So look at what two clusters actually is:

```r
cl2 <- cutree(hcWard, 2)
table(cl2)
split(rownames(states), cl2)[[1]]
round(mean(silhouette(cl2, dScaled)[, 3]), 3)
```

```
cl2
 1  2 
11 39 

 [1] "Alabama"        "Arkansas"       "Georgia"        "Kentucky"      
 [5] "Louisiana"      "Mississippi"    "New Mexico"     "North Carolina"
 [9] "South Carolina" "Tennessee"      "West Virginia" 

[1] 0.341
```

With two clusters under Ward linkage, cluster 1 has 11 states, and cluster 2 has the remaining 39. 

Report the diagnostics, say which $k$ you chose, and say why you overrode them if you did.
Picking $k = 4$ here is defensible. Picking $k = 4$ and not mentioning that the silhouette 
preferred 2 clusters is not as defensible.

We continue with $k = 4$ on the grounds that it is the more informative description, 
and we will be honest about cluster 3 not being too informative relative to the others.

## Reading the Clusters {#profiles}

A clustering you cannot describe in words is a clustering that is uninformative. 
Cluster means on the standardized scale are the an easy way to describe, because they 
read as "how many standard deviations above average".

```r
round(aggregate(as.data.frame(statesScaled), by = list(cluster = clusters4),
                FUN = mean), 2)
```

```
  cluster Population Income Illiteracy LifeExp Murder HSGrad Frost  Area
1       1      -0.23  -1.30       1.39   -1.18   1.09  -1.42 -0.72 -0.23
2       2      -0.87   3.06       0.54   -1.17   1.06   1.68  0.91  5.81
3       3       0.72   0.41      -0.07    0.06   0.24   0.14 -0.58 -0.03
4       4      -0.48   0.19      -0.73    0.65  -0.87   0.57  0.87 -0.13
```

**Cluster 1** (11 states) is 1.39 SD above average on illiteracy, 
1.42 below on high-school graduation, 1.30 below on income, 1.18 below on life expectancy, 
and 1.09 above on murder. This is a standout group, and the silhouette agrees at 0.487.

**Cluster 2** is Alaska, at 5.81 SD on area and 3.06 on income. A singleton cluster 
is the algorithm telling you it found an outlier, not a group. That is useful information, 
but you might also argue that it is a wasted cluster. One of your four groups is describing one state.

**Cluster 3** (18 states) is 0.72 SD above average on population and within 0.6 SD of average 
on everything else. So, I suppose we could call this group the populous states. However, the low silhouette suggest that this is not the most cohesive grouping.

**Cluster 4** (20 states) is 0.87 above on frost, 0.87 below on murder, 0.73 below on illiteracy, 0.65 above on life expectancy.

![](../assets/images/clustering-classification-plots/1-cluster-map.png)

The map was not used in the fitting and neither was anything geographic, yet cluster 1 is contiguous and cluster 4 is close to it. States that are near each other tend to resemble each other, which may be true based on your knowledge of United States.

The right-hand panel is the standard way to view clusters in more than two dimensions, where we project onto the first two principal components and colour by cluster.

```r
round(summary(pca)$importance[, 1:3], 3)
round(pca$rotation[, 1:2], 2)
```

```
                         PC1   PC2   PC3
Standard deviation     1.897 1.277 1.054
Proportion of Variance 0.450 0.204 0.139
Cumulative Proportion  0.450 0.654 0.793

             PC1   PC2
Population  0.13  0.41
Income     -0.30  0.52
Illiteracy  0.47  0.05
LifeExp    -0.41 -0.08
Murder      0.44  0.31
HSGrad     -0.42  0.30
Frost      -0.36 -0.15
Area       -0.03  0.59
```

PC1 loads positively on illiteracy and murder and negatively on life expectancy, graduation, and income, so it is a socioeconomic axis, and the clusters separate along it. 
Two cautions. The two components hold 65.4 percent of the variance, so points that look close in that panel may be far apart in the other 34.6 percent. 
And the clustering was performed in all eight dimensions, not in this plane. 
The picture is a view of the result, not the result itself.

## Comparing Two Partitions {#comparing}

We often ask how much two clusterings agree. Since labels are arbitrary, you cannot compare them elementwise. 
You compare pairs of observations instead. For each of the $\binom{n}{2}$ pairs, did the two partitions agree about whether that pair belongs together?

The Rand index is the proportion of pairs on which they agree,

$$\text{RI} = \frac{a + d}{\binom{n}{2}}$$

with $a$ the pairs together in both and $d$ the pairs apart in both. The adjusted Rand index corrects for the agreement expected by chance,

$$\text{ARI} = \frac{\text{RI} - E[\text{RI}]}{\max(\text{RI}) - E[\text{RI}]}$$

giving 1 for identical partitions and about 0 for unrelated ones. It can go negative.

```r
table(ward = clusters4, complete = completeClusters4)
round(c(rand = randIndex(clusters4, completeClusters4),
        adjustedRand = adjustedRandIndex(clusters4, completeClusters4)), 3)
```

```
    complete
ward  1  2  3  4
   1 11  0  0  0
   2  0  1  0  0
   3  0  0 18  0
   4  0  0  2 18
```

```
        rand adjustedRand 
       0.941        0.866 
```

Ward and complete linkage disagree about two states out of fifty. 
Note that the cross-tabulation is one of the better ways to diagnose clustering aggreement,
since it shows you which clusters correspond and where the disagreement sits.

Why bother adjusting? Because the Rand index is high even for partitions with no relationship at all.

```r
set.seed(11)
randomA <- sample(1:4, 50, replace = TRUE)
randomB <- sample(1:4, 50, replace = TRUE)
round(c(rand = randIndex(randomA, randomB),
        adjustedRand = adjustedRandIndex(randomA, randomB)), 3)
```

```
        rand adjustedRand 
       0.643        0.016 
```

Two partitions drawn at random score 0.643 on the Rand index. 
With four groups most pairs are apart in both partitions, and the index counts 
every one of those as agreement. The adjusted version returns 0.016. 
Use the adjusted Rand index. 

## External Labels Are a Comparison {#external}

Now bring back `state.region`, which has been sitting out of the analysis.

```r
table(region, cluster = clusters4)
round(c(ARIward = adjustedRandIndex(region, clusters4),
        ARIcomplete = adjustedRandIndex(region, completeClusters4),
        ARIaverage = adjustedRandIndex(region, cutree(hcAverage, 4)),
        ARIsingle = adjustedRandIndex(region, cutree(hcSingle, 4))), 3)
```

```
               cluster
region           1  2  3  4
  Northeast      0  0  2  7
  South         10  0  6  0
  North Central  0  0  5  7
  West           1  1  5  6

    ARIward ARIcomplete  ARIaverage   ARIsingle 
      0.161       0.137       0.108      -0.006 
```

The best agreement is 0.161. Ten of the sixteen southern states are in cluster 1
and no other region contributes more than one, so there is a real association, 
but region and cluster are far from the same partition.

The lower ARI value doesn't mean too much here. Nothing in the data was geographic. 
We clustered income, illiteracy, murder, frost, graduation, life expectancy, population, 
and area, and the algorithm found the structure in those variables. The Northeast splits 
across clusters 3 and 4 because New York and Vermont differ on the things we measured. 
An ARI of 0.161 against region is might be a finding about how much socioeconomics tracks geography.

In unsupervised learning an external label is another variable you chose not to cluster on, and comparing against it answers "does my structure line up with this known structure". 
It does not answer "is my clustering right", because that question has no answer. 
The one time you should treat high external agreement as validation is when you have 
generated the known groups yourself, as we did with the rings.

> Published clustering work is full of ARI tables against labels that were never the target, 
reported as though higher is better. Say what the comparison is for.

## Divisive Clustering {#divisive}

Everything so far has been agglomerative, working bottom up. 
The other direction starts with all 50 states in one cluster and splits recursively. 
`cluster::diana()` implements the standard version, and `cluster::agnes()` 
is the bottom-up counterpart.

```r
ag <- agnes(statesScaled, metric = "euclidean", method = "ward")
di <- diana(statesScaled, metric = "euclidean")

round(c(agglomerativeCoefficient = ag$ac, divisiveCoefficient = di$dc), 3)
table(agnes = cutree(as.hclust(ag), 4), diana = cutree(as.hclust(di), 4))
round(adjustedRandIndex(cutree(as.hclust(ag), 4), cutree(as.hclust(di), 4)), 3)
```

```
agglomerativeCoefficient      divisiveCoefficient 
                   0.898                    0.811 

     diana
agnes  1  2  3  4
    1 11  0  0  0
    2  0  1  0  0
    3  1  0 10  7
    4  0  0  1 19

[1] 0.531
```

![](../assets/images/clustering-classification-plots/1-agnes-diana.png)

The two approaches agree on cluster 1 and on Alaska, and disagree substantially elsewhere,
at ARI 0.531. They are not interchangeable. Bottom up makes its hardest decisions first, 
on individual points with the least information available, and a *bad* early merge can never 
be undone. Top down makes its most consequential decision first, the initial split, 
with all the data in view. Divisive is the more expensive option and the less commonly used one.

The `ac` and `dc` coefficients both measure how much structure the tree found, on a 0 to 1 scale, with values near 1 meaning strong clustering. They are useful for comparing methods on the same data and nothing else.

```r
round(sapply(c("average", "single", "complete", "ward"),
             function(m) agnes(statesScaled, method = m)$ac), 3)
```

```
 average   single complete     ward 
   0.796    0.770    0.820    0.898 
```

Ward scores highest, as it tends to, because the coefficient rewards the balanced 
well-separated trees Ward produces. Both coefficients rise with $n$, so they cannot 
be compared across datasets of different sizes.

# YOU TRY! {#you-try}

Work through these for the next 20 minutes. The data ships with `MASS`.

```r
library(MASS)
data(UScereal)   
?UScereal
```

**Part 1. Choose your columns.** `UScereal` has eleven columns. Find the numeric ones, then look at them and decide which are measurements of the cereal. One numeric column is a shelf position, coded 1, 2, 3. Leave it out of the clustering and keep it aside, we will use it in Part 7.

**Part 2. Does scale matter here?** Build the variance-share table from Part A for your chosen columns. Which two variables would dominate an unstandardized Euclidean distance, and how much of the total do they hold between them? Then, standardize the variables.

**Part 3. Four trees.** Fit single, complete, average and `ward.D2`. Plot all four dendrograms with the cereal names as labels. Cut each at $k = 3$ and tabulate the sizes. Which method chained, and how badly?

**Part 4. Fidelity.** Compute the cophenetic correlation for all four. Does the ranking match what you saw on the state data? Does the winner give you the clusters you would want to use?

**Part 5. Choose k.** Produce the WSS curve for $k = 1, \ldots, 8$ and the mean silhouette for $k = 2, \ldots, 8$ under Ward. Where is the elbow, where is the silhouette maximum, and which do you believe?

**Part 6. Describe them.** Cut Ward's tree at $k = 3$ and report the cluster means on the standardized scale. Give each cluster a name in five words or fewer. If you cannot name one, say so and explain what that tells you.

**Part 7. An external comparison.** Cross-tabulate your clusters against `shelf`, and separately against `mfr`. Compute both adjusted Rand indices. One of them is near zero. Before you compute it, predict which, and why.

**Part 8. The honest summary.** Three sentences for someone deciding whether to use your clustering. Name the distance, the linkage, and $k$; say what the groups are; say which diagnostic you overruled and why.

**Going further.** Re-run Part 3 using correlation distance, `as.dist(1 - cor(t(Z)))`, where `Z` is your standardized matrix. On the state data that change moved the $k = 4$ Ward solution by an ARI of 0.643, meaning a third of the pair relationships changed. How much does it move here?

# So... what did we learn? {#summary}

1. Clustering has no response variable. 
2. Exhaustive search is not available. Splitting 50 states four ways can be done in about $5.3 \times 10^{28}$ ways, so every method in this series is a heuristic.
3. SOn the raw state data, area carried 99.72 percent of the total variance, and the resulting clusters were Alaska, Texas, eight large western states, and the other forty.
4. Standardizing equalizes variances; it does not remove outliers. Alaska still sat 5.81 SD from average on area and came out as its own cluster.
5. All four linkages merge identically while clusters are singletons. On these data complete and Ward first disagreed at step 13 of 49.
6. Heights are comparable within a dendrogram and not across methods. The final merge ran from 5.957 under single linkage to 15.789 under Ward, on the same distances.
7. The left-to-right order of a dendrogram is arbitrary. There are $2^{49}$ valid orderings of this one, so adjacent leaves prove nothing.
8. Single linkage chains. It returned 47 states and three singletons at $k = 4$, and walked a 16-point bridge to merge two clearly separate blobs.
9. Linkage is an assumption about shape. On two concentric rings, single linkage scored ARI 1.000 while complete scored $-0.036$, worse than chance.
10. Cophenetic correlation measures how honestly the tree represents the distances, not how useful the clusters are. Average linkage won at 0.856 and Ward came last at 0.597.
11. The elbow said $k = 4$, the silhouette and the largest height gap said $k = 2$. Both readings were defensible and the disagreement is the finding.
12. Mean silhouette hides its distribution. Behind an overall 0.274 sat one cluster at 0.487, one at 0.066, a singleton at 0, and seven states with negative values.
13. Use the adjusted Rand index. Two partitions drawn at random scored 0.643 unadjusted and 0.016 adjusted.
14. An external label is a comparison, not a grading key. Agreement with region reached only 0.161, and that is a statement about the United States rather than about the method.

# Next Time {#next-time}

Today the number of clusters was a decision we made after the fact, by cutting a tree that had already been built. Next session it becomes an input. Centroid-based methods ask you for $k$ first, then iterates between assigning points to the nearest centre and recomputing the centres, which is faster than hierarchical clustering and scales to data where a 1225-entry distance matrix would become a 50-million-entry one. We will fit k-means and k-medoids, see why k-means is not deterministic and what `nstart` does about it, revisit the elbow and silhouette as selection tools rather than as diagnostics after the fact, and look at stability under resampling. We also return to the rings, which k-means handles no better than Ward did, and to Alaska, which a mean is far more sensitive to than a medoid.

# References {#references}

**The methods.**

- Ward, J. H. (1963). Hierarchical grouping to optimize an objective function. *Journal of the American Statistical Association*, 58(301), 236-244.
- Lance, G. N. and Williams, W. T. (1967). A general theory of classificatory sorting strategies: 1. Hierarchical systems. *The Computer Journal*, 9(4), 373-380. The update formula that unifies the linkages.
- Murtagh, F. and Legendre, P. (2014). Ward's hierarchical agglomerative clustering method: which algorithms implement Ward's criterion? *Journal of Classification*, 31(3), 274-295. The `ward.D` against `ward.D2` question, settled.

**Diagnostics.**

- Sokal, R. R. and Rohlf, F. J. (1962). The comparison of dendrograms by objective methods. *Taxon*, 11(2), 33-40. The cophenetic correlation.
- Rousseeuw, P. J. (1987). Silhouettes: a graphical aid to the interpretation and validation of cluster analysis. *Journal of Computational and Applied Mathematics*, 20, 53-65.
- Hubert, L. and Arabie, P. (1985). Comparing partitions. *Journal of Classification*, 2(1), 193-218. The adjusted Rand index.

**Books.**

- Kaufman, L. and Rousseeuw, P. J. (1990). *Finding Groups in Data: An Introduction to Cluster Analysis*. Wiley. The source of the `cluster` package, `agnes`, `diana`, and the silhouette.
- Everitt, B. S., Landau, S., Leese, M. and Stahl, D. (2011). *Cluster Analysis*, 5th edition. Wiley.
- Hastie, T., Tibshirani, R. and Friedman, J. (2009). *The Elements of Statistical Learning*, 2nd edition. Springer. Chapter 14.3.
- James, G., Witten, D., Hastie, T. and Tibshirani, R. (2021). *An Introduction to Statistical Learning*, 2nd edition. Springer. Chapter 12.

**Data.**

- Run `?state.x77`, `?state.region` and `?UScereal` for the variable definitions and original sources. The state data is drawn from the 1977 *Statistical Abstract of the United States*.
- Venables, W. N. and Ripley, B. D. (2002). *Modern Applied Statistics with S*, 4th edition. Springer. The `MASS` package.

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
