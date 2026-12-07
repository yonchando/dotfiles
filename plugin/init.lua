local autopairs = require('nvim-autopairs')

autopairs.setup({})

-- indent blankline
require('ibl').setup({
    scope = {
        show_start = false,
        show_end = false,
    },
})
vim.opt.list = true
vim.opt.listchars:append('space:⋅')
vim.opt.fillchars:append('lastline:⋅')

-- multiple cursor
require('multiple-cursors').setup({
    pre_hook = function()
        autopairs.disable()
    end,
    post_hook = function()
        autopairs.enable()
    end,
})

-- undo tree
vim.keymap.set('n', '<leader>u', vim.cmd.UndotreeToggle, {
    desc = 'Undo tree toggle',
})

local ok, angular = pcall(require, 'angular')
if ok then
    vim.keymap.set('n', '<A-@>', angular.related, { desc = 'Angular: switch ts / html / spec / style' })
end
