# "Nice numbers" (1, 2, 5 × 10^k), after Heckbert (Graphics Gems, 1990)
function nicenum(x::Float64, rounded::Bool)
    e = floor(log10(x))
    f = x / 10.0^e
    nf = if rounded
        f < 1.5 ? 1.0 : f < 3.0 ? 2.0 : f < 7.0 ? 5.0 : 10.0
    else
        f <= 1.0 ? 1.0 : f <= 2.0 ? 2.0 : f <= 5.0 ? 5.0 : 10.0
    end
    return nf * 10.0^e
end

"""
    niceticks(lo, hi; target = 6) -> (ticks, step)

Round tick positions inside `[lo, hi]`, aiming at roughly `target` ticks.
"""
function niceticks(lo::Float64, hi::Float64; target::Int = 6)
    hi > lo || throw(ArgumentError("Trazo: axis limits must satisfy hi > lo (got $lo, $hi)"))
    step = nicenum((hi - lo) / max(target - 1, 1), true)
    kmin = ceil(Int, lo / step - 1e-9)
    kmax = floor(Int, hi / step + 1e-9)
    ticks = [k * step for k in kmin:kmax]
    return ticks, step
end

"""
    ticklabels(ticks, step) -> Vector{String}

Format tick values with the same number of decimals, avoiding float noise
such as `0.30000000000000004` and `-0.0`.
"""
function ticklabels(ticks::Vector{Float64}, step::Float64)
    isempty(ticks) && return String[]
    vals = [abs(v) < 1e-9 * step ? 0.0 : v for v in ticks]
    m = maximum(abs, vals)
    if m >= 1e6 || (m > 0 && m < 1e-3)
        fmt = Printf.Format("%.3g")
        labels = [v == 0 ? "0" : Printf.format(fmt, v) for v in vals]
    else
        d = max(0, -floor(Int, log10(step) + 1e-9))
        if d == 0
            labels = [string(round(Int, v)) for v in vals]
        else
            fmt = Printf.Format("%.$(d)f")
            labels = [Printf.format(fmt, v) for v in vals]
        end
    end
    # Typographic minus sign (U+2212) instead of hyphen
    return [replace(l, "-" => "−") for l in labels]
end
