# Contributing to Trazo.jl

Thank you for your interest. Before opening a pull request, please note the project's rules:

- **No new dependencies.** Trazo uses only Julia's standard library (`Printf`, `Statistics`). Pull requests that add a registered package, a JLL/binary artifact or a call to an external program will be closed, even if the feature is good.
- **Pure Julia, SVG only.** No other output formats inside the package.
- **Keep it small.** Prefer simple, readable code over generality. Large features that need a new subsystem are better as a separate package built on top of Trazo.
- **Tests and an example.** Every new feature needs tests in `test/runtests.jl` and, when it is visual, an example in `examples/demo.jl`.
- **Code comments in English.**

Bug reports are always welcome. Please include a minimal script and, if possible, the SVG it produces.
