" Colorizer integration tests. Each Test_ function gets a clean Vim process.
set nocompatible
set encoding=utf-8
set termguicolors t_Co=256 ignorecase noswapfile
set nohlsearch
let s:root = fnamemodify(expand('<sfile>:p'), ':h:h')
execute 'set runtimepath^=' . fnameescape(s:root)

" These settings must be made before sourcing the plugin.
if $COLORIZER_TEST ==# 'auto_filetype'
  let g:colorizer_auto_filetype = 'css'
elseif $COLORIZER_TEST ==# 'auto_mapping'
  let g:colorizer_auto_map = 1
elseif $COLORIZER_TEST ==# 'auto_color'
  let g:colorizer_auto_color = 1
endif
runtime plugin/ColorizerPlugin.vim

" Make alpha compositing and foreground contrast independent of the colorscheme.
highlight Normal guifg=#FFFFFF guibg=#000000

function! s:Buffer(lines) abort
  call setline(1, a:lines)
  setlocal nomodified
  call cursor(1, 1)
endfunction

function! s:Matches() abort
  return filter(getmatches(), 'v:val.group =~# "^Color_" && v:val.group !=# "Color_Error"')
endfunction

function! s:Applies(match, lnum) abort
  if has_key(a:match, 'pattern')
    return getline(a:lnum) =~# a:match.pattern
  endif
  " ANSI and nroff use matchaddpos(), not matchadd().
  for i in range(1, 8)
    let pos = get(a:match, 'pos' . i, [])
    if !empty(pos) && pos[0] == a:lnum
      return 1
    endif
  endfor
  return 0
endfunction

function! s:Attr(group, property) abort
  let attr = synIDattr(synIDtrans(hlID(a:group)), a:property . '#', 'gui')
  return toupper(substitute(attr, '^#', '', ''))
endfunction

function! s:Colors(lnum, property) abort
  let matches = filter(s:Matches(), 's:Applies(v:val, a:lnum)')
  return sort(map(matches, 's:Attr(v:val.group, a:property)'))
endfunction

function! s:AssertBg(lnum, expected) abort
  call assert_equal(a:expected, s:Colors(a:lnum, 'bg'), getline(a:lnum))
endfunction

function! s:AssertFg(lnum, expected) abort
  call assert_equal(a:expected, s:Colors(a:lnum, 'fg'), getline(a:lnum))
endfunction

function! s:AssertSynBg(lnum, col, expected) abort
  let group = synIDattr(synID(a:lnum, a:col, 1), 'name')
  call assert_match('^Color_', group, getline(a:lnum))
  call assert_equal(a:expected, s:Attr(group, 'bg'), getline(a:lnum))
endfunction

function! s:CheckLines(lines, expected) abort
  call s:Buffer(a:lines)
  ColorHighlight
  for i in range(len(a:lines))
    call s:AssertBg(i + 1, a:expected[i])
  endfor
endfunction

function! s:Test_hex_short() abort
  call s:CheckLines(['#abc', '#012', '#Ff0'], [['AABBCC'], ['001122'], ['FFFF00']])
endfunction

function! s:Test_hex_long() abort
  call s:CheckLines(['#123abc', '#FEDCBA', '#000000', '#FFFFFF'],
        \ [['123ABC'], ['FEDCBA'], ['000000'], ['FFFFFF']])
endfunction

function! s:Test_hex_alpha() abort
  call s:CheckLines(['#C80000FF', '#C8000080', '#C8000000', '#FF000080'],
        \ [['C80000'], ['650000'], ['000000'], ['800000']])
endfunction

function! s:Test_hex_boundaries() abort
  call s:CheckLines(['#12', '#12345', '#1234567', '#123456789', '#abcg',
        \ '#123456z', '#abc-suffix', '#123456_suffix'],
        \ [[], [], [], [], [], [], ['AABBCC'], ['123456']])
endfunction

function! s:Test_hex_custom_pattern() abort
  let g:colorizer_hex_pattern = ['0x', '\x\{6}', '\>']
  call s:CheckLines(['0x123ABC', '#445566', '0x12345'], [['123ABC'], [], []])
endfunction

function! s:Test_multiple_colors() abort
  call s:CheckLines(['#ABCDEF #112233 rgb(10,20,30)'], [['0A141E', '112233', 'ABCDEF']])
endfunction

function! s:Test_unicode() abort
  call s:CheckLines([nr2char(0x03B1) . ' #123456 ' . nr2char(0x2603)], [['123456']])
endfunction

function! s:Test_color_function_boundaries() abort
  let lines = [
        \ 'local color = HexToRGB(0xF6B742FF)',
        \ 'customrgb(22, 42, 62)',
        \ 'customrgba(23, 43, 63, 0.5)',
        \ 'customhsl(11, 21%, 31%)',
        \ 'customhsla(12, 22%, 32%, 0.5)',
        \ 'rgb(22, 42, 62)',
        \ 'background: rgba(23, 43, 63, 0.5)',
        \ 'color: hsl(11, 21%, 31%)',
        \ 'background: hsla(12, 22%, 32%, 0.5)']
  let expected = [[], [], [], [], [], ['162A3E'], ['0C1620'], ['60453E'], ['322420']]
  call s:CheckLines(lines, expected)

  ColorClear
  ColorHighlight syntax
  call assert_equal([], s:Matches())
  for lnum in range(1, len(lines))
    let col = match(getline(lnum), '\c\%(rgb\|hsl\)a\?(') + 1
    call assert_true(col > 0, getline(lnum))
    if empty(expected[lnum - 1])
      call assert_notmatch('^Color_', synIDattr(synID(lnum, col, 1), 'name'), getline(lnum))
    else
      call s:AssertSynBg(lnum, col, expected[lnum - 1][0])
    endif
  endfor
endfunction

function! s:Test_rgb_integer() abort
  call s:CheckLines(['rgb(255, 0, 0)', 'rgb(0,128,255)', 'rgb(1, 2, 3)'],
        \ [['FF0000'], ['0080FF'], ['010203']])
endfunction

function! s:Test_rgb_leading_space() abort
  call s:CheckLines(['rgb( 1, 2, 3 )', "rgb(\t4, 5, 6\t)",
        \ 'rgb( 100%,0%,50% )', 'rgba( 200,100,50,0.5)'],
        \ [['010203'], ['040506'], ['FF007F'], ['643219']])
endfunction

function! s:Test_rgb_percent() abort
  call s:CheckLines(['rgb(100%,0%,50%)', 'rgb(0%,100%,0%)'],
        \ [['FF007F'], ['00FF00']])
endfunction

function! s:Test_rgb_clamping() abort
  call s:CheckLines(['rgb(300, 10, 999)'], [['FF0AFF']])
endfunction

function! s:Test_rgba_alpha() abort
  call s:CheckLines(['rgba(200,100,50,0)', 'rgba(200,100,50,0.5)', 'rgba(200,100,50,1)'],
        \ [['000000'], ['643219'], ['C86432']])
endfunction

function! s:Test_hsl_primary() abort
  call s:CheckLines(['hsl(0,100%,50%)', 'hsl(120,100%,50%)', 'hsl(240,100%,50%)',
        \ 'hsl(60,100%,50%)'], [['FF0000'], ['00FF00'], ['0000FF'], ['FFFF00']])
endfunction

function! s:Test_hsl_lightness() abort
  call s:CheckLines(['hsl(42,0%,50%)', 'hsl(42,100%,0%)', 'hsl(42,100%,100%)',
        \ 'hsl(360,100%,50%)'], [['808080'], ['000000'], ['FFFFFF'], ['FF0000']])
endfunction

function! s:Test_hsla_opaque() abort
  call s:CheckLines(['hsla(0,100%,50%,1)', 'hsla(120,100%,50%,1)'],
        \ [['FF0000'], ['00FF00']])
endfunction

function! s:Test_hsla_alpha() abort
  call s:CheckLines(['hsla(0,100%,50%,0)', 'hsla(0,100%,50%,0.5)',
        \ 'hsla(0,100%,50%,1)', 'hsla(120,100%,50%,0.5)'],
        \ [['000000'], ['800000'], ['FF0000'], ['008000']])
endfunction

function! s:Test_alpha_light_background() abort
  highlight Normal guifg=#000000 guibg=#FFFFFF
  call s:CheckLines(['rgba(200,100,50,0)', 'rgba(200,100,50,0.5)',
        \ 'rgba(200,100,50,1)', 'hsla(0,100%,50%,0.5)', '#FF000080', '#12345600'],
        \ [['FFFFFF'], ['E4B299'], ['C86432'], ['FF8080'], ['FF7F7F'], ['FFFFFF']])
endfunction

function! s:Test_alpha_colored_background() abort
  highlight Normal guibg=#A1B2C3
  call s:CheckLines(['rgba(1,2,3,0)', 'rgba(1,2,3,0.5)',
        \ 'rgba(161,178,195,0.5)', 'hsla(0,100%,50%,0.5)'],
        \ [['A1B2C3'], ['515A63'], ['A1B2C3'], ['D05962']])
endfunction

function! s:Test_alpha_named_background() abort
  highlight Normal guibg=White
  call s:CheckLines(['rgba(0,0,0,0)', 'hsla(0,100%,50%,0.5)'],
        \ [['FFFFFF'], ['FF8080']])
endfunction

function! s:Test_alpha_terminal_background() abort
  set notermguicolors t_Co=256
  highlight Normal guibg=#FFFFFF ctermbg=67
  call s:CheckLines(['rgba(1,3,5,0)', 'rgba(1,3,5,0.5)', 'hsla(0,100%,50%,0.5)', '#12345600'],
        \ [['5F87AF'], ['30455A'], ['AF4458'], ['5F87AF']])
endfunction

function! s:Test_alpha_terminal_black() abort
  set notermguicolors t_Co=256
  highlight Normal guibg=#FFFFFF ctermbg=0
  call s:CheckLines(['rgba(200,100,50,0)', 'rgba(200,100,50,0.5)'],
        \ [['000000'], ['643219']])
endfunction

function! s:Test_alpha_undefined_background() abort
  highlight Normal guibg=NONE ctermbg=NONE
  call s:CheckLines(['rgba(200,100,50,0)', 'hsla(0,100%,50%,0.5)', '#12345600'],
        \ [['C86432'], ['FF0000'], ['123456']])
endfunction

function! s:Test_css_names() abort
  call s:CheckLines(['red', 'green', 'blue', 'gray', 'aliceblue'],
        \ [['FF0000'], ['008000'], ['0000FF'], ['808080'], ['F0F8FF']])
endfunction

function! s:Test_names_case() abort
  call s:CheckLines(['ReD', 'BLUE', 'AliceBlue'], [['FF0000'], ['0000FF'], ['F0F8FF']])
endfunction

function! s:Test_names_boundaries() abort
  call s:CheckLines(['white-space', 'blue-green', 'reddish', 'myred', 'white', 'green'],
        \ [[], [], [], [], ['FFFFFF'], ['008000']])
endfunction

function! s:Test_x11_names() abort
  let g:colorizer_x11_names = 1
  call s:CheckLines(['green', 'gray', 'grey', 'gray50'],
        \ [['00FF00'], ['BEBEBE'], ['BEBEBE'], ['7F7F7F']])
endfunction

function! s:Test_custom_names() abort
  let g:colorizer_custom_colors = {'mycustom': '#123456', 'red': '#112233'}
  call s:CheckLines(['mycustom', 'red', 'blue'], [['123456'], ['112233'], ['0000FF']])
endfunction

function! s:Test_disable_names() abort
  let g:colorizer_colornames = 0
  call s:CheckLines(['red', '#112233'], [[], ['112233']])
endfunction

function! s:Test_disable_hex() abort
  let g:colorizer_hex = 0
  call s:CheckLines(['#112233', 'rgb(1,2,3)'], [[], ['010203']])
endfunction

function! s:Test_disable_functions() abort
  let g:colorizer_rgb = 0
  let g:colorizer_rgba_disable = 1
  let g:colorizer_hsla = 0
  call s:CheckLines(['rgb(1,2,3)', 'rgba(1,2,3,1)', 'hsl(0,100%,50%)',
        \ 'hsla(0,100%,50%,1)', '#112233'], [[], [], [], [], ['112233']])
endfunction

function! s:Test_skip_comments() abort
  let g:colorizer_skip_comments = 1
  call s:Buffer(['#112233', '// #445566', '// rgb(1,2,3)', 'rgb(4,5,6)'])
  syntax match ColorizerTestComment /^\/\/.*/
  highlight link ColorizerTestComment Comment
  call assert_equal('Comment', synIDattr(synIDtrans(synID(2, 5, 1)), 'name'))
  ColorHighlight
  call s:AssertBg(1, ['112233'])
  call s:AssertBg(2, [])
  call s:AssertBg(3, [])
  call s:AssertBg(4, ['040506'])
endfunction

function! s:Test_empty() abort
  call s:CheckLines(['', 'nothing to highlight'], [[], []])
  call assert_equal([], s:Matches())
endfunction

function! s:Test_range() abort
  " Matches are patterns spanning the window: distinct colors make discovery
  " within the requested range observable without assuming positional matches.
  call s:Buffer(['#123456', '#234567', '#345678', '#456789'])
  2,3ColorHighlight
  call s:AssertBg(1, [])
  call s:AssertBg(2, ['234567'])
  call s:AssertBg(3, ['345678'])
  call s:AssertBg(4, [])
endfunction

function! s:Test_clear() abort
  call s:Buffer(['#112233 sentinel'])
  let id = matchadd('ErrorMsg', 'sentinel')
  ColorHighlight
  call s:AssertBg(1, ['112233'])
  ColorClear
  call assert_equal([], s:Matches())
  call assert_equal([id], map(getmatches(), 'v:val.id'), 'unrelated match survives')
endfunction

function! s:Test_toggle() abort
  call s:Buffer(['#112233'])
  ColorToggle
  call s:AssertBg(1, ['112233'])
  ColorToggle
  call assert_equal([], s:Matches())
  ColorToggle
  call s:AssertBg(1, ['112233'])
endfunction

function! s:Test_force_refresh() abort
  call s:Buffer(['#112233'])
  ColorHighlight
  call s:AssertBg(1, ['112233'])
  call setline(1, '#445566')
  ColorHighlight!
  call s:AssertBg(1, ['445566'])
  call assert_equal(1, len(s:Matches()), 'stale match removed')
endfunction

function! s:Test_duplicate_in_buffer() abort
  call s:CheckLines(['#112233 #112233', '#112233'], [['112233'], ['112233']])
  call assert_equal(1, len(s:Matches()), 'one pattern per distinct color spelling')
endfunction

function! s:Test_repeat_match() abort
  " Three spellings of the same RGB value need distinct patterns.
  call s:Buffer(['#112233', '#123', 'rgb(17,34,51)', '#ABCDEF', '#aabbcc', '#AABBCC'])
  ColorHighlight
  let matches = s:Matches()
  call assert_equal(6, len(matches))
  for i in range(3)
    ColorHighlight
    call assert_equal(matches, s:Matches(), 'existing match IDs and patterns stay unchanged')
  endfor
  for lnum in range(1, 3)
    call s:AssertBg(lnum, ['112233'])
  endfor
  call s:AssertBg(4, ['ABCDEF'])
  call s:AssertBg(5, ['AABBCC'])
  call s:AssertBg(6, ['AABBCC'])

  " Newly discovered colors must still be added to the cache.
  call append('$', '#445566')
  ColorHighlight
  call s:AssertBg(7, ['445566'])
  call assert_equal(7, len(s:Matches()))
  let updated = s:Matches()
  ColorHighlight
  call assert_equal(updated, s:Matches())
endfunction

function! s:Test_repeat_positional_match() abort
  call s:Buffer(["\e[31mSAMPLE\e[0m", "\e[31mSAMPLE\e[0m", "A\bA B\bB", "A\bA"])
  ColorHighlight
  let matches = s:Matches()
  call assert_equal(5, len(matches), 'distinct locations must not be collapsed')
  call s:AssertFg(1, ['CD0000'])
  call s:AssertFg(2, ['CD0000'])
  call assert_equal(2, len(filter(copy(matches), 's:Applies(v:val, 3)')))
  call assert_equal(1, len(filter(copy(matches), 's:Applies(v:val, 4)')))
  ColorHighlight
  call assert_equal(matches, s:Matches(), 'positional matches must not be duplicated')
  ColorClear
  call assert_equal([], s:Matches(), 'clear must remove nroff and ANSI matches')
endfunction

function! s:Test_repeat_after_matchdelete() abort
  call s:Buffer(['#112233 sentinel'])
  highlight link UnrelatedNONE ErrorMsg
  let unrelated = matchadd('UnrelatedNONE', 'sentinel')
  ColorHighlight
  call s:AssertBg(1, ['112233'])
  call matchdelete(s:Matches()[0].id)
  call assert_equal([], s:Matches())
  ColorHighlight
  call s:AssertBg(1, ['112233'])
  call assert_equal(1, len(s:Matches()))
  call assert_equal([unrelated], map(filter(getmatches(), 'v:val.group ==# "UnrelatedNONE"'), 'v:val.id'))
  ColorClear
  call assert_equal([unrelated], map(getmatches(), 'v:val.id'), 'unrelated match survives ColorClear')
endfunction

function! s:Test_repeat_window_match() abort
  call s:Buffer(['#112233'])
  ColorHighlight
  let first = s:Matches()
  noautocmd new
  call s:Buffer(['#112233'])
  ColorHighlight
  call s:AssertBg(1, ['112233'])
  let second = s:Matches()
  ColorHighlight
  call assert_equal(second, s:Matches())
  noautocmd wincmd p
  ColorHighlight
  call assert_equal(first, s:Matches())
endfunction

function! s:Test_repeat_syntax() abort
  call s:Buffer(['#112233', 'rgb(1,2,3)'])
  ColorHighlight syntax
  call assert_equal([], s:Matches())
  call s:AssertSynBg(1, 1, '112233')
  ColorHighlight syntax
  call assert_equal([], s:Matches())
  call s:AssertSynBg(1, 1, '112233')
  call s:AssertSynBg(2, 1, '010203')
endfunction

function! s:Test_syntax_mode() abort
  call s:Buffer(['#112233', 'rgb(1,2,3)', 'hsl(0,100%,50%)', 'red'])
  ColorHighlight syntax
  call assert_equal([], s:Matches())
  call s:AssertSynBg(1, 1, '112233')
  call s:AssertSynBg(2, 1, '010203')
  call s:AssertSynBg(3, 1, 'FF0000')
  call s:AssertSynBg(4, 1, 'FF0000')
endfunction

function! s:Test_syntax_option() abort
  let g:colorizer_syntax = 1
  call s:Buffer(['#112233'])
  ColorHighlight
  call assert_equal([], s:Matches())
  call s:AssertSynBg(1, 1, '112233')
endfunction

function! s:Test_match_override() abort
  let g:colorizer_syntax = 1
  call s:Buffer(['#112233'])
  ColorHighlight match
  call s:AssertBg(1, ['112233'])
  call assert_notmatch('^Color_', synIDattr(synID(1, 1, 1), 'name'))
endfunction

function! s:Test_preserve_buffer() abort
  let lines = ['prefix #112233', 'rgb(1,2,3)', 'end']
  call s:Buffer(lines)
  call cursor(2, 5)
  let @/ = 'unrelated-search'
  setlocal readonly nomodifiable nomodified
  normal! zt
  let view = winsaveview()
  ColorHighlight
  call assert_equal(lines, getline(1, '$'))
  call assert_equal(view, winsaveview())
  call assert_equal('unrelated-search', @/)
  call assert_equal([1, 0, 0], [&l:readonly, &l:modifiable, &l:modified])
  call s:AssertBg(1, ['112233'])
  call s:AssertBg(2, ['010203'])
endfunction

function! s:Test_contrast() abort
  call s:CheckLines(['#000000', '#FFFFFF'], [['000000'], ['FFFFFF']])
  call s:AssertFg(1, ['FFFFFF'])
  call s:AssertFg(2, ['000000'])
endfunction

function! s:Test_contrast_command() abort
  call s:Buffer(['#000000', '#FFFFFF'])
  ColorHighlight
  ColorContrast
  call assert_equal(1, g:colorizer_fgcontrast)
  call s:AssertFg(1, ['DDDDDD'])
  call s:AssertFg(2, ['222222'])
endfunction

function! s:Test_swap_command() abort
  call s:Buffer(['#112233'])
  ColorHighlight
  ColorSwapFgBg
  call s:AssertFg(1, ['112233'])
  ColorSwapFgBg
  call s:AssertFg(1, ['112233'])
  call s:AssertBg(1, ['FFFFFF'])
  ColorSwapFgBg
  call s:AssertBg(1, ['112233'])
endfunction

function! s:Test_ansi_standard() abort
  call s:Buffer(["\e[31mSAMPLE\e[0m", "\e[42mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['CD0000'])
  call s:AssertBg(2, ['00CD00'])
  call assert_equal(2, &l:conceallevel)
endfunction

function! s:Test_ansi_256() abort
  call s:Buffer(["\e[38;5;67mSAMPLE\e[0m", "\e[48;5;21mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['5F87AF'])
  call s:AssertBg(2, ['0000FF'])
endfunction

function! s:Test_ansi_truecolor() abort
  call s:Buffer(["\e[38;2;12;22;56mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['0C1638'])
endfunction

function! s:Test_ansi_256_foreground() abort
  call s:Buffer(["\e[38;5;196mSAMPLE\e[0m", "\e[38;5;34mSAMPLE\e[0m",
        \ "\e[38:5:196mSAMPLE\e[0m", '\033[38;5;196mSAMPLE\033[0m',
        \ "\e[38;5;142mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['FF0000'])
  call s:AssertFg(2, ['00AF00'])
  call s:AssertFg(3, ['FF0000'])
  call s:AssertFg(4, ['FF0000'])
  call s:AssertFg(5, ['AFAF00'])
  for lnum in range(1, 5)
    call s:AssertBg(lnum, [''])
  endfor
endfunction

function! s:Test_ansi_truecolor_foreground() abort
  call s:Buffer(["\e[38;2;12;34;56mSAMPLE\e[0m", "\e[38;2;96;32;31mSAMPLE\e[0m",
        \ "\e[38:2:12:34:56mSAMPLE\e[0m", "\e[38:2:0:12:34:56mSAMPLE\e[0m",
        \ "\e[38;2;42;34;56mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['0C2238'])
  call s:AssertFg(2, ['60201F'])
  call s:AssertFg(3, ['0C2238'])
  call s:AssertFg(4, ['0C2238'])
  call s:AssertFg(5, ['2A2238'])
  for lnum in range(1, 5)
    call s:AssertBg(lnum, [''])
  endfor
endfunction

function! s:Test_ansi_mixed_colors() abort
  call s:Buffer(["\e[38;5;196;48;5;21mSAMPLE\e[0m",
        \ "\e[38;2;12;34;56;48;2;90;31;97mSAMPLE\e[0m",
        \ "\e[31;48;2;12;34;56mSAMPLE\e[0m",
        \ "\e[38;5;196;42mSAMPLE\e[0m",
        \ "\e[38;2;12;34;56m\e[48;5;21mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['FF0000'])
  call s:AssertBg(1, ['0000FF'])
  call s:AssertFg(2, ['0C2238'])
  call s:AssertBg(2, ['5A1F61'])
  call s:AssertFg(3, ['CD0000'])
  call s:AssertBg(3, ['0C2238'])
  call s:AssertFg(4, ['FF0000'])
  call s:AssertBg(4, ['00CD00'])
  call s:AssertFg(5, ['0C2238'])
  call s:AssertBg(5, ['0000FF'])
endfunction

function! s:Test_ansi_color_order() abort
  call s:Buffer(["\e[38;5;196;32mSAMPLE\e[0m", "\e[31;38;5;196mSAMPLE\e[0m",
        \ "\e[31;1mSAMPLE\e[0m", "\e[01;31mSAMPLE\e[0m", "\e[91mSAMPLE\e[0m",
        \ "\e[101mSAMPLE\e[0m", "\e[1;31;22mSAMPLE\e[0m",
        \ "\e[31;48;5;21;0;32mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['00CD00'])
  call s:AssertFg(2, ['FF0000'])
  call s:AssertFg(3, ['FF0000'])
  call s:AssertFg(4, ['FF0000'])
  call s:AssertFg(5, ['FF0000'])
  call s:AssertBg(6, ['FF0000'])
  call s:AssertFg(7, ['CD0000'])
  call s:AssertFg(8, ['00CD00'])
  call s:AssertBg(8, [''])
endfunction

function! s:Test_ansi_invalid_arguments() abort
  call s:Buffer(["\e[38;5;999;31mSAMPLE\e[0m", "\e[38;2;999;34;56;32mSAMPLE\e[0m",
        \ "\e[58;2;12;34;56;31mSAMPLE\e[0m"])
  ColorHighlight
  call s:AssertFg(1, ['CD0000'])
  call s:AssertFg(2, ['00CD00'])
  call s:AssertFg(3, ['CD0000'])
endfunction

function! s:Test_ansi_clear() abort
  call s:Buffer(["\e[31mSAMPLE\e[0m"])
  setlocal conceallevel=1 concealcursor=n
  ColorHighlight
  call assert_equal(2, &l:conceallevel)
  ColorClear
  call assert_equal(1, &l:conceallevel)
  call assert_equal('n', &l:concealcursor)
  call assert_equal([], s:Matches())
endfunction

function! s:Test_vim_highlight() abort
  setfiletype vim
  let g:colorizer_colornames = 0
  call s:Buffer(['hi SampleGroup guifg=#112233 guibg=#445566'])
  ColorHighlight
  call assert_equal('112233', s:Attr('Color_SampleGroup', 'fg'))
  call assert_equal('445566', s:Attr('Color_SampleGroup', 'bg'))
  call assert_true(len(filter(s:Matches(), 'v:val.group ==# "Color_SampleGroup"')) > 0)
endfunction

function! s:Test_taskwarrior() abort
  file sample.theme
  let g:colorizer_colornames = 0
  call s:Buffer(['color.foo=red on blue'])
  ColorHighlight
  call s:AssertFg(1, ['FF0000'])
  call s:AssertBg(1, ['0000FF'])
endfunction

function! s:Test_palette_256() abort
  set notermguicolors t_Co=256
  call assert_equal(0, Colorizer#RGB2Term('#000000', '!'))
  call assert_equal(15, Colorizer#RGB2Term('#FFFFFF', '!'))
  call assert_equal(67, Colorizer#RGB2Term('#5F87AF', '!'))
  call assert_equal(244, Colorizer#RGB2Term('#808080', '!'))
  Term2RGB 67
  call assert_equal('5F87AF', s:Attr('Color_5F87AF', 'bg'))
endfunction

function! s:Test_palette_88() abort
  set notermguicolors t_Co=88
  call assert_equal(43, Colorizer#RGB2Term('#8BCDFF', '!'))
endfunction

function! s:Test_palette_highlight() abort
  set notermguicolors t_Co=256
  call s:CheckLines(['#5F87AF'], [['5F87AF']])
  let match = s:Matches()[0]
  call assert_equal('67', synIDattr(hlID(match.group), 'bg', 'cterm'))
endfunction

function! s:Test_auto_filetype() abort
  call s:Buffer(['#112233'])
  setfiletype css
  call s:AssertBg(1, ['112233'])
endfunction

function! s:Test_auto_mapping() abort
  call assert_equal('<Plug>Colorizer', maparg('<Leader>cC', 'n'))
  call assert_equal('<Plug>Colorizer', maparg('<Leader>cC', 'x'))
  call assert_equal('<Plug>ColorContrast', maparg('<Leader>cT', 'n'))
  call assert_equal('<Plug>ColorFgBg', maparg('<Leader>cF', 'n'))
endfunction

function! s:Test_auto_color() abort
  call assert_true(exists('#Colorizer#InsertLeave'))
  call assert_true(exists('#Colorizer#BufWinEnter'))
  call Colorizer#AutoCmds(0)
  call assert_false(exists('#Colorizer#InsertLeave'))
endfunction

function! s:Test_local_autocommands() abort
  call s:Buffer(['#112233'])
  ColorHighlight
  call assert_true(exists('#FTColorizer#BufWinEnter#<buffer>'))
  ColorClear
  call assert_false(exists('#FTColorizer#BufWinEnter#<buffer>'))
endfunction

function! s:Test_window_scope() abort
  call s:Buffer(['#112233'])
  ColorHighlight
  noautocmd new
  call s:Buffer(['#445566'])
  ColorHighlight
  call s:AssertBg(1, ['445566'])
  ColorClear
  call assert_equal([], s:Matches())
  noautocmd wincmd p
  call s:AssertBg(1, ['112233'])
endfunction

function! s:Test_nroff() abort
  call s:Buffer(["A\bA", "_\bB"])
  ColorHighlight
  let bold = filter(s:Matches(), 's:Applies(v:val, 1)')
  let underline = filter(s:Matches(), 's:Applies(v:val, 2)')
  call assert_equal(1, len(bold))
  call assert_equal(1, len(underline))
  if len(bold) == 1 && len(underline) == 1
    call assert_equal('1', synIDattr(hlID(bold[0].group), 'bold', 'gui'))
    call assert_equal('1', synIDattr(hlID(underline[0].group), 'underline', 'gui'))
  endif
endfunction

function! s:Test_vim_cterm_assignment() abort
  setfiletype vim
  let g:colorizer_vimhighlight = 0
  call s:CheckLines(['let x = "ctermfg=67"'], [['5F87AF']])
endfunction

function! s:Test_palette_88_highlight() abort
  set notermguicolors t_Co=88
  call s:CheckLines(['#8BCDFF'], [['8BCDFF']])
  let match = s:Matches()[0]
  call assert_equal('43', synIDattr(hlID(match.group), 'bg', 'cterm'))
endfunction

function! s:Test_disable_ansi() abort
  let g:colorizer_term = 0
  call s:Buffer(["\e[31mSAMPLE\e[0m", '#112233'])
  ColorHighlight
  call assert_equal([], filter(s:Matches(), 's:Applies(v:val, 1)'))
  call s:AssertBg(2, ['112233'])
endfunction

try
  if $COLORIZER_TEST !~# '^[a-z0-9_]\+$'
    throw 'Invalid test name: ' . $COLORIZER_TEST
  endif
  if exists('*s:Test_' . $COLORIZER_TEST)
    call call(function('s:Test_' . $COLORIZER_TEST), [])
  elseif exists('*s:Known_' . $COLORIZER_TEST)
    call call(function('s:Known_' . $COLORIZER_TEST), [])
  else
    throw 'Unknown test: ' . $COLORIZER_TEST
  endif
  call assert_notmatch('Some error occurred here', execute('messages'))
catch
  call add(v:errors, v:exception . ' at ' . v:throwpoint)
endtry
if !empty(v:errors)
  for error in v:errors
    echomsg error
  endfor
  cquit 1
endif
qa!
