local autopairs = require('nvim-autopairs')
autopairs.setup({})

-- indent blankline
require('ibl').setup({
    scope = {
        show_start = false,
        show_end = false,
    },
})
vim.o.list = true
vim.opt.listchars:append('space:⋅')

-- undo tree
vim.keymap.set('n', '<leader>u', vim.cmd.UndotreeToggle, {
    desc = 'Undo tree toggle',
})

local ok, angular = pcall(require, 'angular')
if ok then
    vim.keymap.set('n', '<A-@>', angular.related, { desc = 'Angular: switch ts / html / spec / style' })
end
