-- multiple cursor
local cursor = require('multiple-cursors')
local autopairs = require('nvim-autopairs')

cursor.setup({
    pre_hook = function()
        autopairs.disable()
    end,
    post_hook = function()
        autopairs.enable()
    end,
})

local function remove_last_cursor()
    local vcs = require('multiple-cursors.virtual_cursors')
    if vcs.get_num_virtual_cursors() == 0 then
        return
    end

    -- newest = highest seq; for seq ties (e.g. 0), the one added later in the list
    local last, last_idx
    vcs.visit_all_ignore_lock(function(vc, idx)
        if not last or vc.seq > last.seq or (vc.seq == last.seq and idx > last_idx) then
            last, last_idx = vc, idx
        end
    end)

    local lnum, col, curswant = last.lnum, last.col, last.curswant
    vcs.remove_by_pos(lnum, col)
    -- step the real cursor back to where that cursor was added
    vim.fn.cursor({ lnum, col, 0, curswant })

    if vcs.get_num_virtual_cursors() == 0 then
        require('multiple-cursors').deinit(true)
    end
end

local keys = {
    {
        keymap = '<C-n>',
        cmd = function()
            vim.cmd('MultipleCursorsAddDown')
        end,
        desc = 'MultipleCursor: Add multiple cursor down',
    },
    {
        keymap = '<C-p>',
        cmd = function()
            vim.cmd('MultipleCursorsAddUp')
        end,
        desc = 'MultipleCursor: Add multiple cursor up',
    },
    {
        keymap = '<A-j>',
        cmd = function()
            vim.cmd('MultipleCursorsAddJumpNextMatch')
        end,
        desc = 'MultipleCursor: Select next match',
    },
    {
        keymap = '<A-k>',
        cmd = function()
            vim.cmd('MultipleCursorsAddJumpPrevMatch')
        end,
        desc = 'MultipleCursor: Select previous match',
    },
    {
        keymap = '<A-J>',
        mode = { 'n' },
        cmd = remove_last_cursor,
        desc = 'MultipleCursor: Remove last added cursor',
    },
    {
        keymap = '<A-x>',
        cmd = function()
            vim.cmd('MultipleCursorsJumpNextMatch')
        end,
        desc = 'MultipleCursor: Skip current line',
    },
    {
        keymap = '<A-d>',
        cmd = function()
            vim.cmd('MultipleCursorsAddDelete')
        end,
        desc = 'MultipleCursor: Add or delete on locked cursor',
    },
    {
        keymap = '<leader>a',
        cmd = function()
            vim.cmd('MultipleCursorsAddMatches')
        end,
        desc = 'MultipleCursor: Select all match under cursor',
    },
    {
        keymap = '<A-l>',
        cmd = function()
            vim.cmd('MultipleCursorsLock')
        end,
        desc = 'MultipleCursor: Lock cursors',
    },
}

for _, value in pairs(keys) do
    local mode = value.mode or { 'n', 'x' }
    vim.keymap.set(mode, value.keymap, value.cmd, { desc = value.desc })
end

vim.keymap.set('v', '<A-J>', 'J', { noremap = true, desc = 'Join line' })
