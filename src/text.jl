# Approximate glyph widths (in em) for a Helvetica-like sans-serif font.
# Used only for layout (margins, legend box); the viewer renders the real text.
function charwidth(c::Char)
    c in "il.,:;|!'" && return 0.28
    c in "fjtrI()[] -" && return 0.36
    c in "mwMW" && return 0.85
    isdigit(c) && return 0.56
    isuppercase(c) && return 0.68
    return 0.52
end

estwidth(s::AbstractString, fs::Real) = fs * sum(charwidth, s; init = 0.0)

xmlesc(s::AbstractString) =
    replace(String(s), "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", "\"" => "&quot;")

# Compact number formatting for SVG coordinates (2 decimals, no trailing ".0")
function f2(x::Real)
    r = round(Float64(x); digits = 2)
    return (r == trunc(r) && abs(r) < 1e15) ? string(trunc(Int, r)) : string(r)
end
