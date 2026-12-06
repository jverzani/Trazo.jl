# 3D rendering: orthographic projection onto the SVG plane.
# Surfaces are drawn as quads sorted back to front (painter's algorithm).

function lim3(v::Vector{Float64}, fixed)
    fixed === nothing || return fixed
    f = filter(isfinite, v)
    isempty(f) && return (0.0, 1.0)
    return padded(extrema(f), 0.0, false)
end

function limits3d(fig::Figure)
    xs = Float64[]
    ys = Float64[]
    zs = Float64[]
    for s in fig.series
        append!(xs, s.x)
        append!(ys, s.y)
        append!(zs, isempty(s.z) ? vec(s.zmat) : s.z)
    end
    return lim3(xs, fig.xlims), lim3(ys, fig.ylims), lim3(zs, fig.zlims)
end

dot3(a, b) = a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
sgn(v::Real) = v >= 0 ? 1.0 : -1.0

function render3d_body(io::IO, fig::Figure, W::Real, H::Real)
    fs = fig.fontsize
    (xlo, xhi), (ylo, yhi), (zlo, zhi) = limits3d(fig)

    # --- view: data are mapped to the box [-0.5, 0.5]² × [-h, h] ---
    BZ = 0.8                                   # box height relative to its base
    h = BZ / 2
    az, el = deg2rad(fig.camera[1]), deg2rad(fig.camera[2])
    d = (cos(el) * cos(az), cos(el) * sin(az), sin(el))        # towards the viewer
    r = (-sin(az), cos(az), 0.0)                                # screen right
    up = (-sin(el) * cos(az), -sin(el) * sin(az), cos(el))     # screen up
    nx(x) = (x - xlo) / (xhi - xlo) - 0.5
    ny(y) = (y - ylo) / (yhi - ylo) - 0.5
    nz(z) = ((z - zlo) / (zhi - zlo) - 0.5) * BZ

    # --- fit the projected box into the drawing area ---
    corners = [(a, b, c) for a in (-0.5, 0.5), b in (-0.5, 0.5), c in (-h, h)]
    Xs = [dot3(p, r) for p in corners]
    Ys = [dot3(p, up) for p in corners]
    top = isempty(fig.title) ? 10.0 : 1.5fs + 14
    ax0 = 10 + 3.5fs + (isempty(fig.zlabel) ? 0.0 : 1.5fs)
    cbar = showcolorbar(fig)
    clo, chi = color_limits(fig)
    ax1 = W - 10 - 2fs - (cbar ? colorbar_width(fig, clo, chi) : 0.0)
    ay0 = top + fs
    ay1 = H - 10 - 3fs
    scale = 0.92 * min((ax1 - ax0) / (maximum(Xs) - minimum(Xs)),
                      (ay1 - ay0) / (maximum(Ys) - minimum(Ys)))
    Xc = (maximum(Xs) + minimum(Xs)) / 2
    Yc = (maximum(Ys) + minimum(Ys)) / 2
    cx = (ax0 + ax1) / 2
    cy = (ay0 + ay1) / 2
    scr(p) = (cx + scale * (dot3(p, r) - Xc), cy - scale * (dot3(p, up) - Yc))
    function pt(p)
        X, Y = scr(p)
        return string(f2(X), ",", f2(Y))
    end
    function seg(a, b)
        X1, Y1 = scr(a)
        X2, Y2 = scr(b)
        return "<line x1=\"$(f2(X1))\" y1=\"$(f2(Y1))\" x2=\"$(f2(X2))\" y2=\"$(f2(Y2))\"/>"
    end
    poly(ps) = "<polygon points=\"" * join((pt(p) for p in ps), " ") * "\"/>"

    # Back walls (facing away from the viewer) and front edges for the axes
    ub, vb, wb = -0.5 * sgn(d[1]), -0.5 * sgn(d[2]), -h * sgn(d[3])
    uf, vf = -ub, -vb

    xt, xstep = niceticks(xlo, xhi; target = 5)
    yt, ystep = niceticks(ylo, yhi; target = 5)
    zt, zstep = niceticks(zlo, zhi; target = 6)
    xl, yl, zl = ticklabels(xt, xstep), ticklabels(yt, ystep), ticklabels(zt, zstep)

    println(io, "<rect width=\"$(f2(W))\" height=\"$(f2(H))\" fill=\"white\"/>")

    # --- back panes and grid ---
    print(io, "<g fill=\"#f5f5f5\" stroke=\"#cccccc\" stroke-width=\"1\" stroke-linejoin=\"round\">")
    print(io, poly(((ub, -0.5, -h), (ub, 0.5, -h), (ub, 0.5, h), (ub, -0.5, h))))
    print(io, poly(((-0.5, vb, -h), (0.5, vb, -h), (0.5, vb, h), (-0.5, vb, h))))
    print(io, poly(((-0.5, -0.5, wb), (0.5, -0.5, wb), (0.5, 0.5, wb), (-0.5, 0.5, wb))))
    println(io, "</g>")
    if fig.grid
        print(io, "<g stroke=\"#d9d9d9\" stroke-width=\"1\">")
        for x in xt
            u = nx(x)
            print(io, seg((u, -0.5, wb), (u, 0.5, wb)), seg((u, vb, -h), (u, vb, h)))
        end
        for y in yt
            v = ny(y)
            print(io, seg((-0.5, v, wb), (0.5, v, wb)), seg((ub, v, -h), (ub, v, h)))
        end
        for z in zt
            w = nz(z)
            print(io, seg((ub, -0.5, w), (ub, 0.5, w)), seg((-0.5, vb, w), (0.5, vb, w)))
        end
        println(io, "</g>")
    end

    # --- colours: surfaces use the colormap unless a colour is given ---
    colors = String[]
    k = 0
    for s in fig.series
        if !isempty(s.color)
            push!(colors, s.color)
        elseif s.kind === :surface
            push!(colors, "")
        else
            k += 1
            push!(colors, PALETTE[mod1(k, length(PALETTE))])
        end
    end

    # --- surfaces: quads sorted back to front ---
    quads = Tuple{Float64,String}[]
    for (s, c) in zip(fig.series, colors)
        s.kind === :surface || continue
        Z = s.zmat
        zmin, zspan = clo, (chi > clo ? chi - clo : 1.0)    # shared colormap limits
        op = s.alpha < 1 ? " fill-opacity=\"$(f2(s.alpha))\"" : ""
        for j in 1:(size(Z, 1) - 1), i in 1:(size(Z, 2) - 1)
            z4 = (Z[j, i], Z[j, i + 1], Z[j + 1, i + 1], Z[j + 1, i])
            all(isfinite, z4) || continue
            P = ((nx(s.x[i]), ny(s.y[j]), nz(z4[1])),
                 (nx(s.x[i + 1]), ny(s.y[j]), nz(z4[2])),
                 (nx(s.x[i + 1]), ny(s.y[j + 1]), nz(z4[3])),
                 (nx(s.x[i]), ny(s.y[j + 1]), nz(z4[4])))
            depth = sum(p -> dot3(p, d), P) / 4
            fc = isempty(c) ? colormap((sum(z4) / 4 - zmin) / zspan) : c
            push!(quads, (depth, "<polygon points=\"" * join((pt(p) for p in P), " ") *
                                 "\" fill=\"$fc\"$op/>"))
        end
    end
    sort!(quads; by = first)
    if !isempty(quads)
        print(io, "<g stroke=\"#000000\" stroke-opacity=\"0.15\" stroke-width=\"0.4\" stroke-linejoin=\"round\">")
        for q in quads
            print(io, q[2])
        end
        println(io, "</g>")
    end

    # Polyline through 3D points, split at non-finite values
    function poly3(pts, attrs)
        cur = String[]
        for (x, y, z) in pts
            if isfinite(x) && isfinite(y) && isfinite(z)
                push!(cur, pt((nx(x), ny(y), nz(z))))
            else
                length(cur) > 1 && println(io, "<polyline points=\"", join(cur, " "), "\" ", attrs, "/>")
                empty!(cur)
            end
        end
        length(cur) > 1 && println(io, "<polyline points=\"", join(cur, " "), "\" ", attrs, "/>")
        return nothing
    end

    # --- wireframes, curves and points (drawn over the surfaces) ---
    for (s, c) in zip(fig.series, colors)
        attrs = "fill=\"none\" stroke=\"$c\" stroke-width=\"$(f2(s.lw))\"" * dasharray(s.ls, s.lw) *
                " stroke-opacity=\"$(f2(s.alpha))\" stroke-linejoin=\"round\" stroke-linecap=\"round\""
        if s.kind === :wireframe && s.ls !== :none
            Z = s.zmat
            for j in axes(Z, 1)
                poly3(((s.x[i], s.y[j], Z[j, i]) for i in axes(Z, 2)), attrs)
            end
            for i in axes(Z, 2)
                poly3(((s.x[i], s.y[j], Z[j, i]) for j in axes(Z, 1)), attrs)
            end
        elseif !isempty(s.z)
            if s.kind === :line && s.ls !== :none
                poly3(zip(s.x, s.y, s.z), attrs)
            end
            if s.marker !== :none
                marker_group_open(io, c, s.alpha)
                for (x, y, z) in zip(s.x, s.y, s.z)
                    (isfinite(x) && isfinite(y) && isfinite(z)) || continue
                    q = scr((nx(x), ny(y), nz(z)))
                    draw_marker(io, s.marker, q[1], q[2], s.ms)
                end
                println(io, "</g>")
            end
        end
    end

    # --- axes: front edges of the floor (x, y) and the leftmost vertical edge (z) ---
    cand = ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))
    uz, vz = cand[argmin([scr((a, b, wb))[1] for (a, b) in cand])]
    tk = 0.03                                  # tick length in box units
    print(io, "<g stroke=\"#333333\" stroke-width=\"1\">")
    print(io, seg((-0.5, vf, wb), (0.5, vf, wb)), seg((uf, -0.5, wb), (uf, 0.5, wb)),
          seg((uz, vz, -h), (uz, vz, h)))
    for x in xt
        u = nx(x)
        print(io, seg((u, vf, wb), (u, vf + tk * sgn(vf), wb)))
    end
    for y in yt
        v = ny(y)
        print(io, seg((uf, v, wb), (uf + tk * sgn(uf), v, wb)))
    end
    for z in zt
        q = scr((uz, vz, nz(z)))
        print(io, "<line x1=\"$(f2(q[1] - 5))\" y1=\"$(f2(q[2]))\" x2=\"$(f2(q[1]))\" y2=\"$(f2(q[2]))\"/>")
    end
    println(io, "</g>")

    # --- tick labels ---
    # Labels that fall on a box corner shared with another labelled axis would
    # overlap: the z axis keeps its label at its corner, the x axis keeps the
    # one at the front corner (where the x and y axes meet).
    near(a, b) = abs(a - b) < 1e-9
    print(io, "<g text-anchor=\"middle\">")
    for (x, lab) in zip(xt, xl)
        u = nx(x)
        (near(vz, vf) && near(u, uz)) && continue           # z-axis corner
        q = scr((u, vf + 0.1 * sgn(vf), wb))
        print(io, "<text x=\"$(f2(q[1]))\" y=\"$(f2(q[2] + 0.35fs))\">", xmlesc(lab), "</text>")
    end
    for (y, lab) in zip(yt, yl)
        v = ny(y)
        near(v, vf) && continue                              # front corner (x axis)
        (near(uz, uf) && near(v, vz)) && continue            # z-axis corner
        q = scr((uf + 0.1 * sgn(uf), v, wb))
        print(io, "<text x=\"$(f2(q[1]))\" y=\"$(f2(q[2] + 0.35fs))\">", xmlesc(lab), "</text>")
    end
    println(io, "</g>")
    print(io, "<g text-anchor=\"end\">")
    for (z, lab) in zip(zt, zl)
        q = scr((uz, vz, nz(z)))
        print(io, "<text x=\"$(f2(q[1] - 8))\" y=\"$(f2(q[2] + 0.35fs))\">", xmlesc(lab), "</text>")
    end
    println(io, "</g>")

    # --- axis labels ---
    if !isempty(fig.xlabel)
        q = scr((0.0, vf + 0.24 * sgn(vf), wb))
        println(io, "<text x=\"$(f2(q[1]))\" y=\"$(f2(q[2] + 0.35fs))\" text-anchor=\"middle\">",
                xmlesc(fig.xlabel), "</text>")
    end
    if !isempty(fig.ylabel)
        q = scr((uf + 0.24 * sgn(uf), 0.0, wb))
        println(io, "<text x=\"$(f2(q[1]))\" y=\"$(f2(q[2] + 0.35fs))\" text-anchor=\"middle\">",
                xmlesc(fig.ylabel), "</text>")
    end
    if !isempty(fig.zlabel)
        q = scr((uz, vz, 0.0))
        zw = isempty(zl) ? 0.0 : maximum(s -> estwidth(s, fs), zl)
        println(io, "<text transform=\"translate($(f2(q[1] - 8 - zw - 0.9fs)),$(f2(q[2]))) rotate(-90)\" ",
                "text-anchor=\"middle\">", xmlesc(fig.zlabel), "</text>")
    end

    # --- legend (fixed corner) and title ---
    items = legend_items(fig.series, colors)
    if fig.legend !== :none && !isempty(items)
        box = (Float64(ax0), Float64(ax1), Float64(ay0), Float64(ay1))
        lx, ly = legend_corner(fig, items, fig.legend, box)   # outer positions fall back to topright
        draw_legend_box(io, fig, items, Float64(lx), Float64(ly))
    end
    cbar && draw_colorbar(io, fig, ax1 + CBAR_GAP, ay0 + 0.5fs, ay1 - 0.5fs, clo, chi)
    if !isempty(fig.title)
        println(io, "<text x=\"$(f2(W / 2))\" y=\"$(f2(10 + 1.25fs))\" text-anchor=\"middle\" ",
                "font-size=\"$(f2(1.25fs))\" font-weight=\"bold\">", xmlesc(fig.title), "</text>")
    end
    return nothing
end
