# Statistics for boxplots and violins (Statistics stdlib for quantiles and moments)

"""
    box_stats(g) -> (q1, median, q3, whisker_low, whisker_high, outliers)

Tukey boxplot: whiskers reach the most extreme data within 1.5 × IQR of the box.
"""
function box_stats(g::Vector{Float64})
    v = sort(g)
    q1, med, q3 = quantile(v, (0.25, 0.5, 0.75); sorted = true)
    iqr = q3 - q1
    flo, fhi = q1 - 1.5iqr, q3 + 1.5iqr
    inside = [x for x in v if flo <= x <= fhi]
    wlo, whi = isempty(inside) ? (q1, q3) : (first(inside), last(inside))
    outliers = [x for x in v if x < flo || x > fhi]
    return q1, med, q3, wlo, whi, outliers
end

"""
    kde_curve(v; n = 80) -> (ys, densities)

Gaussian kernel density estimate over the data range, with Silverman's rule of thumb
for the bandwidth. Densities are not normalised (only their shape is used).
"""
function kde_curve(v::Vector{Float64}; n::Int = 80)
    N = length(v)
    sv = sort(v)
    sd = N > 1 ? std(sv) : 0.0
    q1, q3 = quantile(sv, (0.25, 0.75); sorted = true)
    iqr = q3 - q1
    spread = iqr > 0 ? min(sd, iqr / 1.34) : sd
    spread > 0 || (spread = 0.1 * max(abs(mean(sv)), 1.0))
    h = 0.9 * spread * N^(-1 / 5)
    lo, hi = sv[1], sv[end]
    if hi - lo < 1e-12
        lo -= h
        hi += h
    end
    ys = collect(range(lo, hi; length = n))
    dens = [sum(exp(-0.5 * ((y - xi) / h)^2) for xi in v) for y in ys]
    return ys, dens
end
