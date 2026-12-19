vim.loader.enable()

vim.g.clipboard = 'osc52'

vim.g.mapleader = ' '
vim.o.relativenumber = true
vim.wo.number = true
vim.o.mouse = 'a'

vim.o.wrap = false

vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.shiftwidth = 4
vim.o.expandtab = true
vim.o.smartindent = true
vim.o.ignorecase = true
vim.o.smartcase = true

vim.o.spell = true
vim.o.spelllang = 'en_us'

vim.o.termguicolors = true

vim.o.swapfile = false
vim.o.backup = false
vim.o.undofile = true
vim.o.undodir = vim.fn.stdpath('data') .. '/undodir//'

-- Folding (treesitter-based, see plugin/nvim-treesitter.lua)
vim.o.foldlevel = 99
vim.o.foldlevelstart = 99
vim.o.foldtext = ''
-- global so buffers loaded in the background (gd, references) still get treesitter folds;
-- returns 0 for buffers without a parser
vim.o.foldmethod = 'expr'
vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.o.fillchars = 'fold: ,lastline:⋅'

vim.o.signcolumn = 'yes'
vim.o.colorcolumn = '120'
vim.o.isfname = vim.o.isfname .. ',@-@'

-- yank highlight
local highlight_group = vim.api.nvim_create_augroup('YankHighlight', { clear = true })
vim.api.nvim_create_autocmd('TextYankPost', {
    callback = function()
        vim.hl.hl_op()
    end,
    group = highlight_group,
    pattern = '*',
})

-- Khmer (complex script) support.
-- Neovim, tmux and the terminal disagree on cell widths for Khmer clusters, so stale
-- glyphs can stay on screen. Force a full repaint when Khmer text moves or leaves the screen.
local khmer_group = vim.api.nvim_create_augroup('KhmerRender', { clear = true })
local khmer_pattern = '[\\u1780-\\u17ff\\u19e0-\\u19ff]'

vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufWritePost', 'TextChanged', 'InsertLeave' }, {
    group = khmer_group,
    callback = function(args)
        local has_khmer = vim.fn.search(khmer_pattern, 'nw') > 0
        if has_khmer and not vim.b[args.buf].has_khmer then
            -- en_us spell marks every Khmer word as bad and the undercurl adds artifacts
            vim.wo[0][0].spell = false
        end
        vim.b[args.buf].has_khmer = has_khmer
    end,
})

local redraw_pending = false
vim.api.nvim_create_autocmd({ 'BufWinLeave', 'BufDelete', 'BufWipeout', 'WinClosed', 'WinScrolled', 'BufEnter' }, {
    group = khmer_group,
    callback = function(args)
        local buf = vim.api.nvim_buf_is_valid(args.buf) and args.buf or nil
        if not ((buf and vim.b[buf].has_khmer) or vim.b.has_khmer) or redraw_pending then
            return
        end
        redraw_pending = true
        vim.schedule(function()
            redraw_pending = false
            vim.cmd('redraw!')
        end)
    end,
})
