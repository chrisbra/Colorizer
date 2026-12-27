set nocompatible
set termguicolors ignorecase
let s:root = fnamemodify(expand('<sfile>:p'), ':h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
runtime plugin/ColorizerPlugin.vim

call setline(1, [
      \ 'local color = HexToRGB(0xF6B742FF)',
      \ 'customrgb(22, 42, 62)',
      \ 'customrgba(23, 43, 63, 0.5)',
      \ 'customhsl(11, 21%, 31%)',
      \ 'customhsla(12, 22%, 32%, 0.5)',
      \ 'rgb(22, 42, 62)',
      \ 'background: rgba(23, 43, 63, 0.5)',
      \ 'color: hsl(11, 21%, 31%)',
      \ 'background: hsla(12, 22%, 32%, 0.5)'])
ColorHighlight
let s:matches = getmatches()
let s:patterns = map(copy(s:matches), 'get(v:val, "pattern", "")')
call assert_notmatch('Some error occurred here', execute('messages'))
for s:line in range(1, 5)
  call assert_equal([], filter(copy(s:patterns), 'getline(s:line) =~ v:val'), getline(s:line))
endfor
for s:line in range(6, 9)
  call assert_equal(1, len(filter(copy(s:patterns), 'getline(s:line) =~ v:val')), getline(s:line))
endfor

ColorClear
ColorHighlight syntax
call assert_notmatch('^Color_', synIDattr(synID(2, 7, 1), 'name'))
call assert_match('^Color_', synIDattr(synID(6, 1, 1), 'name'))

if !empty(v:errors)
  for error in v:errors
    echomsg error
  endfor
  cquit
endif
qa!
