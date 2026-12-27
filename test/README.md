# Colorizer tests

From the repository root, run:

```sh
make test
```

The suite requires Vim with `+eval`, `+syntax` and `+termguicolors` (not
`vim-tiny`). No GUI, external test framework or installed copy of Colorizer is
needed. To use a different Vim executable:

```sh
make test VIM=/path/to/vim
```

The runner can also be called directly from any working directory:

```sh
test/runtest.sh
# Run only selected cases, including the original regression script:
test/runtest.sh color-function-boundaries rgb_integer syntax_mode
```

Every case uses a fresh Vim instance with no user configuration, viminfo or
swap files. The runner reports every result, displays diagnostics for failures,
and exits non-zero if any case fails. When GNU `timeout` is available, each
case is limited to 30 seconds; set `TEST_TIMEOUT` to override that limit.

## Adding tests

The existing `color-function-boundaries.vim` is run unchanged. Add general
integration tests to `suite.vim` as `function! s:Test_name() abort` functions,
using the helpers to inspect actual matches and highlight attributes rather
than only checking for the absence of error messages. The runner discovers
these functions automatically.

Coverage includes hex, RGB(A), HSL(A), W3C/X11 and custom color names,
configuration overrides, comment handling, match and syntax modes, range
selection, color commands, buffer state, window isolation, automatic
highlighting and mappings, terminal palettes, ANSI sequences, nroff escapes,
Vim highlighting and Taskwarrior themes.

## Known issues

The following opt-in cases describe intended behavior that does not currently
pass on the merged baseline (0a92462). They are deliberately excluded from the
default test target, so new regressions in working features still fail CI.
They are ordinary assertions, not inverted or swallowed failures:

| Test | Current problem |
| --- | --- |
| `rgb_leading_space` | A space immediately after `rgb(` can produce the wrong red component. |
| `ansi_256_foreground` | An indexed foreground escape can be mistaken for a basic ANSI color. |
| `ansi_truecolor_foreground` | RGB components in a true-color escape can be mistaken for basic ANSI codes. |
| `hsla_alpha` | A non-opaque HSLA color is not composited. |
| `alpha_light_background` | Alpha compositing with a non-black Normal background can produce the wrong result. |
| `repeat_match` | Repeated `ColorHighlight` calls can create duplicate matches. |

Run all known issues with:

```sh
test/runtest.sh --known
```

Or select one by name, e.g. `test/runtest.sh hsla_alpha`. These commands return
a non-zero status while the corresponding bug is present. When a bug is fixed,
rename its function from `s:Known_name()` to `s:Test_name()` to promote it to
the default suite.
