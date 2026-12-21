--- @type vim.lsp.Config
return {
    on_attach = function(_, bufnr)
        vim.keymap.set('n', '<leader>op', function()
            vim.lsp.buf.code_action({
                apply = true,
                context = { diagnostics = {}, only = { 'source.organizeImports' } },
            })
        end, { buffer = bufnr, desc = 'Organize imports' })
    end,
}
