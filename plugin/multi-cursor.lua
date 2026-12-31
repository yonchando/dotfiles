vim.keymap.set('v', '<A-J>', 'J', { noremap = true, desc = 'Join line' })

-- multiple cursor (multicursor.nvim, on top of the native :h multicursor)
local ok, mc = pcall(require, 'multicursor')
if not ok then
    return
end

mc.setup()

local keys = {
    {
        keymap = '<C-n>',
        mode = 'n',
        cmd = function()
            mc.add_vertical(1)
        end,
        desc = 'MultipleCursor: Add multiple cursor down',
    },
    {
        keymap = '<C-p>',
        mode = 'n',
        cmd = function()
            mc.add_vertical(-1)
        end,
        desc = 'MultipleCursor: Add multiple cursor up',
    },
    {
        keymap = '<C-n>',
        mode = 'x',
        cmd = 'Q',
        desc = 'MultipleCursor: Add cursor on each selected line',
    },
    {
        keymap = '<A-j>',
        cmd = function()
            mc.match(1)
        end,
        desc = 'MultipleCursor: Select next match',
    },
    {
        keymap = '<A-k>',
        cmd = function()
            mc.match(-1)
        end,
        desc = 'MultipleCursor: Select previous match',
    },
    {
        keymap = '<A-J>',
        mode = 'n',
        cmd = mc.remove_last,
        desc = 'MultipleCursor: Remove last added cursor',
    },
    {
        keymap = '<A-x>',
        cmd = function()
            mc.match(1, true)
        end,
        desc = 'MultipleCursor: Skip current match',
    },
    {
        keymap = '<A-d>',
        mode = 'n',
        cmd = 'Q',
        desc = 'MultipleCursor: Add or delete cursor here, motions only move the real cursor',
    },
    {
        keymap = '<leader>a',
        mode = 'x', -- normal mode is "swap next parameter", see plugin/treesitter.lua
        cmd = mc.match_all,
        desc = 'MultipleCursor: Select all match of selection',
    },
    {
        keymap = '<A-l>',
        mode = 'n',
        cmd = 'q=',
        desc = 'MultipleCursor: Toggle whether motions move all cursors',
    },
    {
        keymap = '<Esc>',
        mode = 'n',
        cmd = mc.clear,
        desc = 'MultipleCursor: Remove all cursors',
    },
}

for _, value in ipairs(keys) do
    vim.keymap.set(value.mode or { 'n', 'x' }, value.keymap, value.cmd, { desc = value.desc })
end

-- One line per cursor, extra cursors or lines are ignored; a single line goes to every cursor
vim.keymap.set('n', 'p', function()
    return mc.put(true)
end, { expr = true, desc = 'Paste after (split over multiple cursors)' })
vim.keymap.set('n', 'P', function()
    return mc.put(false)
end, { expr = true, desc = 'Paste before (split over multiple cursors)' })
