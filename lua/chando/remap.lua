local opts = function(tbl)
    return vim.tbl_extend('keep', { noremap = true, silent = true }, tbl)
end

vim.keymap.set('n', '<leader><leader>x', ':restart <CR>', opts({ desc = 'source %' }))
vim.keymap.set('n', '<A-a>', 'ggVG')
vim.keymap.set('n', 'q', '<Nop>', opts({ desc = 'Disable macro recording' }))

vim.keymap.set('n', '<A-[>', '<C-o>zz', opts({ desc = 'Jump back' }))
vim.keymap.set('n', '<A-]>', '<C-i>zz', opts({ desc = 'Jump forward' }))

vim.keymap.set('n', '<C-d>', '<C-d>zz')
vim.keymap.set('n', '<C-u>', '<C-u>zz')

vim.keymap.set('n', 'n', 'nzzzv')
vim.keymap.set('n', 'N', 'Nzzzv')

vim.keymap.set('n', '<leader>_', 'zM')
vim.keymap.set('n', '<leader>+', 'zR')
vim.keymap.set('n', '<leader>=', 'zO', opts({ desc = 'Unfold all under cursor' }))
vim.keymap.set('n', '<leader>-', 'zc', opts({ desc = 'Fold under cursor' }))

for level = 0, 9 do
    vim.keymap.set('n', '<leader>el' .. level, function()
        vim.wo.foldlevel = level

        if level > 0 then
            vim.cmd('normal! zz')
        end
    end, opts({ desc = 'Expand all to level ' .. level }))
end

vim.keymap.set('n', '<leader>dw', 'diW')
vim.keymap.set('n', "<leader>da'", 'df2"')

vim.keymap.set('n', '<Right>', '10<C-w><')
vim.keymap.set('n', '<Left>', '10<C-w>>')
vim.keymap.set('n', '<Up>', '<C-w>10+')
vim.keymap.set('n', '<Down>', '<C-w>10-')

-- Save and quite
vim.keymap.set({ 'n', 'i' }, '<C-s>', vim.cmd.wa, opts({ desc = 'Save all' }))
vim.keymap.set('n', '<leader>q', vim.cmd.wqa, opts({ desc = 'Save all and exit nvim' }))
vim.keymap.set('n', '<A-q>', ':bd!<CR>', opts({ desc = 'Close buffer without write' }))

-- Split Screen
vim.keymap.set('n', '<leader>sp', vim.cmd.sp, opts({ desc = '[Sp]lit Screen' }))
vim.keymap.set('n', '<leader>vsp', vim.cmd.vs, opts({ desc = '[Sp]lit Screen' }))
vim.keymap.set('n', '<leader>z', vim.cmd.only, opts({ desc = 'Full on current split screen' }))

-- General Config
vim.keymap.set('n', '<leader>/', vim.cmd.nohlsearch, opts({ desc = 'No search highlight' }))
vim.keymap.set('n', '<leader>?', vim.cmd.NoiceDismiss, opts({ desc = 'No search highlight' }))
vim.keymap.set({ 'n', 'v' }, 'L', 'e', opts({ desc = 'Next word at end of word' }))
vim.keymap.set({ 'n', 'v' }, 'H', 'b', opts({ desc = 'Back word at start of word' }))
vim.keymap.set({ 'n', 'v' }, 'J', '3jzz', opts({ desc = 'Move coursor down 3 line' }))
vim.keymap.set({ 'n', 'v' }, 'K', '3kzz', opts({ desc = 'Move coursor up 3 line' }))

-- Yank and Paste with key store
vim.keymap.set({ 'n', 'v' }, '<leader>pa', '"ap', opts({ desc = 'Paste text store in char a' }))
vim.keymap.set({ 'n', 'v' }, '<leader>ps', '"sp', opts({ desc = 'Paste text store in char s' }))
vim.keymap.set({ 'n', 'v' }, '<leader>pd', '"dp', opts({ desc = 'Paste text store in char d' }))
vim.keymap.set({ 'n', 'v' }, '<leader>pp', '"0pdiwP', opts({ desc = 'Paste text store in char d' }))

vim.keymap.set('v', '<leader>ya', '"ay', opts({ desc = 'Yank text in char a' }))
vim.keymap.set('v', '<leader>ys', '"sy', opts({ desc = 'Yank text in char s' }))
vim.keymap.set('v', '<leader>yd', '"dy', opts({ desc = 'Yank text in char d' }))

vim.keymap.set('v', '<C-c>', '"+y', opts({ desc = 'Yank text to clipbaord' }))

vim.keymap.set({ 'v', 'x' }, '<A-f>', '"fy/<C-r>f<CR>', opts({ desc = 'Search select text' }))

vim.keymap.set('i', '<C-z>', '<C-c>ua', opts({ desc = 'Undo back to insert' }))

vim.keymap.set('n', '<leader>E', vim.diagnostic.open_float, opts({ desc = 'Diagnostic open float' }))

vim.keymap.set('n', '<leader>lsr', function()
    vim.cmd('lsp restart')
end, opts({ desc = 'Lsp Restart' }))

vim.keymap.set('t', '<esc><esc>', '<c-\\><c-n>')
vim.keymap.set('t', '<A-w>', '<c-\\><c-n>:bd!<CR>')

local qflistMap = {
    ['<leader>cq'] = 'copen',
    ['<leader>cx'] = 'cclose',
    ['<leader>cw'] = 'cwindow',
}

for key, cmd in pairs(qflistMap) do
    vim.keymap.set('n', key, function()
        vim.cmd(cmd)
    end)
end

-- Project markers; within one folder the first match wins
local test_markers = { 'angular.json', 'pom.xml', 'go.mod' }
local test_cmds = { ['angular.json'] = 'NgTest', ['pom.xml'] = 'MavenTest' }

-- Go calls go.nvim (require('golang')) directly
local go_tests = { ['-n'] = 'test_nearest', ['-f'] = 'test_file', ['-L'] = 'test_last', [''] = 'test_list' }

-- Run test by the project of the cwd (nearest marker, upward); arg is passed to the runner (e.g. '-n' for nearest, '-L' for last)
local function run_test(arg)
    local cwd = vim.fn.getcwd()
    local found = vim.fs.find(test_markers, { path = cwd, upward = true, type = 'file' })[1]
    if not found then
        vim.notify('No test runner: no ' .. table.concat(test_markers, ' / ') .. ' in ' .. cwd, vim.log.levels.WARN)
        return
    end
    local marker = vim.fs.basename(found)
    if marker == 'go.mod' then
        local ok, go = pcall(require, 'golang')
        if not ok then
            vim.notify('go.nvim (golang) not available', vim.log.levels.WARN)
            return
        end
        return go[go_tests[arg or '']]()
    end
    local cmd = test_cmds[marker]
    if vim.fn.exists(':' .. cmd) ~= 2 then
        vim.notify(cmd .. ' command not available', vim.log.levels.WARN)
        return
    end
    vim.cmd(arg and (cmd .. ' ' .. arg) or cmd)
end

vim.keymap.set('n', '<leader>rr', function()
    run_test()
end, opts({ desc = 'Test: pick / run (MavenTest, NgTest, go.nvim)' }))

vim.keymap.set('n', '<leader>rc', function()
    run_test('-n')
end, opts({ desc = 'Test: run nearest at cursor' }))

vim.keymap.set('n', '<leader>rf', function()
    run_test('-f')
end, opts({ desc = 'Test: run current file' }))

vim.keymap.set('n', '<leader>re', function()
    run_test('-L')
end, opts({ desc = 'Test: re-run last' }))

-- Toggle the test output of the runner for this buffer (go.nvim, maven.nvim, angular.nvim)
local function toggle_output(module, name)
    return function()
        local ok, plugin = pcall(require, module)
        if not ok then
            vim.notify(name .. ' not available', vim.log.levels.WARN)
            return
        end
        plugin.test_output()
    end
end

local outputs = {
    go = toggle_output('golang', 'go.nvim (golang)'),
    java = toggle_output('maven', 'maven.nvim'),
    typescript = toggle_output('angular', 'angular.nvim'),
}
outputs.htmlangular = outputs.typescript
outputs.maven_console = outputs.java

vim.keymap.set('n', '<A-4>', function()
    -- Inside an output terminal: toggle (close) that one
    local ft = (vim.b.golang_cmd and 'go') or (vim.b.angular_cmd and 'typescript') or vim.bo.filetype
    local toggle = outputs[ft]
    if not toggle then
        vim.notify('No test output for filetype: ' .. ft, vim.log.levels.WARN)
        return
    end
    toggle()
end, opts({ desc = 'Test: toggle output (go, maven, angular)' }))
