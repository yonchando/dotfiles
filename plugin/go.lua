local ok, go = pcall(require, 'go')

if not ok then
    return
end

go.setup({
    -- gopls is managed by mason-lspconfig; formatting by conform
    lsp_cfg = false,
    lsp_keymaps = false,
    lsp_inlay_hints = { enable = false },
    luasnip = true,
})

-- Buffer-local keymaps for Go files, all under <leader>G
local keymaps = {
    -- test
    { '<leader>Gt', 'GoTest', 'Go test package' },
    { '<leader>Gf', 'GoTestFunc', 'Go test function under cursor' },
    { '<leader>GF', 'GoTestFile', 'Go test current file' },
    { '<leader>Gc', 'GoCoverage', 'Go toggle coverage' },
    { '<leader>Ga', 'GoAddTest', 'Go add test for function' },
    -- navigation
    { '<leader>Gs', 'GoAlt!', 'Go switch source / test file' },
    -- code generation
    { '<leader>Ge', 'GoIfErr', 'Go add if err' },
    { '<leader>Gj', 'GoAddTag json', 'Go add json tags' },
    { '<leader>GJ', 'GoRmTag json', 'Go remove json tags' },
    { '<leader>Gi', 'GoImpl', 'Go implement interface' },
    { '<leader>Gl', 'GoFillStruct', 'Go fill struct' },
    { '<leader>Gw', 'GoFillSwitch', 'Go fill switch' },
    -- tooling
    { '<leader>Gm', 'GoModTidy', 'Go mod tidy' },
    { '<leader>Gr', 'GoRun', 'Go run' },
    { '<leader>Gb', 'GoBuild', 'Go build' },
    { '<leader>Gv', 'GoLint', 'Go lint (golangci-lint)' },
}

vim.api.nvim_create_autocmd('FileType', {
    pattern = { 'go', 'gomod' },
    callback = function(args)
        for _, map in ipairs(keymaps) do
            vim.keymap.set('n', map[1], '<cmd>' .. map[2] .. '<CR>', {
                buffer = args.buf,
                silent = true,
                desc = map[3],
            })
        end
    end,
})
