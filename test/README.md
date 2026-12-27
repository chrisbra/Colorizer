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

All currently recorded regression tests are included in the default suite.

For future known bugs, an opt-in case can be added as
`function! s:Known_name() abort` in `suite.vim`. Its assertions should describe
the intended behavior, not the current bug. Run opt-in tests with:

```sh
test/runtest.sh --known
```

When a bug is fixed, rename its function from `s:Known_name()` to
`s:Test_name()` to promote it to the default suite.
