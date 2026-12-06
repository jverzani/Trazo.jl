# Colormap (viridis) and colorbar, shared by 2D and 3D rendering

# Viridis colormap anchors (RGB, 10 evenly spaced samples)
const VIRIDIS = ((68, 1, 84), (72, 40, 120), (62, 73, 137), (49, 104, 142), (38, 130, 142),
                 (31, 158, 137), (53, 183, 121), (110, 206, 88), (181, 222, 43), (253, 231, 37))

hex2(v::Int) = string(clamp(v, 0, 255); base = 16, pad = 2)
hexcolor(c) = "#" * hex2(c[1]) * hex2(c[2]) * hex2(c[3])

"""
    colormap(t) -> String

Viridis colour for `t ∈ [0, 1]` as a hex string (linear interpolation between anchors).
"""
function colormap(t::Float64)
    t = isfinite(t) ? clamp(t, 0.0, 1.0) : 0.0
    p = t * (length(VIRIDIS) - 1)
    i = min(floor(Int, p), length(VIRIDIS) - 2)
    f = p - i
    a, b = VIRIDIS[i + 1], VIRIDIS[i + 2]
    return "#" * join(hex2(round(Int, a[k] + f * (b[k] - a[k]))) for k in 1:3)
end

# Colormap limits: fig.clims, or the finite range of all colormapped series
function color_limits(fig::Figure)
    fig.clims === nothing || return fig.clims
    v = Float64[]
    for s in fig.series
        iscmapped(s) && append!(v, filter(isfinite, vec(s.zmat)))
    end
    isempty(v) && return (0.0, 1.0)
    lo, hi = extrema(v)
    return hi > lo ? (lo, hi) : (lo - 0.5, hi + 0.5)
end

showcolorbar(fig::Figure) =
    fig.colorbar === :show || (fig.colorbar === :auto && any(iscmapped, fig.series))

const CBAR_GAP = 12.0      # space between plot area and colorbar
const CBAR_W = 14.0        # colorbar width

function colorbar_ticks(clo::Float64, chi::Float64)
    t, st = niceticks(clo, chi; target = 6)
    return t, ticklabels(t, st)
end

# Horizontal space taken by the colorbar, its ticks and labels
function colorbar_width(fig::Figure, clo::Float64, chi::Float64)
    _, labs = colorbar_ticks(clo, chi)
    lw = isempty(labs) ? 0.0 : maximum(l -> estwidth(l, fig.fontsize), labs)
    return CBAR_GAP + CBAR_W + 7 + lw + 6
end

# Vertical colorbar with its left edge at x0, spanning y0 (top) to y1 (bottom)
function draw_colorbar(io::IO, fig::Figure, x0::Float64, y0::Float64, y1::Float64,
                       clo::Float64, chi::Float64)
    fs = fig.fontsize
    SVG_ID[] += 1
    gid = "trazo-cbar-$(SVG_ID[])"
    println(io, "<defs><linearGradient id=\"$gid\" x1=\"0\" y1=\"1\" x2=\"0\" y2=\"0\">")
    for (k, c) in enumerate(VIRIDIS)
        off = (k - 1) / (length(VIRIDIS) - 1)
        println(io, "<stop offset=\"$(f2(off))\" stop-color=\"$(hexcolor(c))\"/>")
    end
    println(io, "</linearGradient></defs>")
    println(io, "<rect x=\"$(f2(x0))\" y=\"$(f2(y0))\" width=\"$(f2(CBAR_W))\" height=\"$(f2(y1 - y0))\" ",
            "fill=\"url(#$gid)\" stroke=\"#333333\" stroke-width=\"1\"/>")
    t, labs = colorbar_ticks(clo, chi)
    xr = x0 + CBAR_W
    print(io, "<g stroke=\"#333333\" stroke-width=\"1\">")
    for v in t
        Y = y1 - (v - clo) / (chi - clo) * (y1 - y0)
        print(io, "<line x1=\"$(f2(xr))\" y1=\"$(f2(Y))\" x2=\"$(f2(xr + 4))\" y2=\"$(f2(Y))\"/>")
    end
    println(io, "</g>")
    print(io, "<g text-anchor=\"start\">")
    for (v, lab) in zip(t, labs)
        Y = y1 - (v - clo) / (chi - clo) * (y1 - y0)
        print(io, "<text x=\"$(f2(xr + 7))\" y=\"$(f2(Y + 0.35fs))\">", xmlesc(lab), "</text>")
    end
    println(io, "</g>")
    return nothing
end
