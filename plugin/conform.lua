local conform = require('conform')
local util = require('conform.util')

conform.setup({
    formatters_by_ft = {
        lua = { 'stylua' },
        -- Conform will run multiple formatters sequentially
        python = { 'isort', 'black' },
        -- You can customize some of the format options for the filetype (:help conform.format)
        rust = { 'rustfmt', lsp_format = 'fallback' },
        -- Conform will run the first available formatter
        javascript = { 'prettierd', 'prettier', stop_after_first = true },
        typescript = { 'prettierd', 'prettier', stop_after_first = true },
        json = { 'prettierd', 'prettier', stop_after_first = true },
        htmlangular = { 'prettierd', 'prettier', stop_after_first = true },
        html = { 'prettierd', 'prettier', stop_after_first = true },
        go = { 'gofmt' },
        java = { 'palantir-java-format' },
        -- projects without vendor/bin/pint fall back to intelephense
        php = { 'pint' },
        sql = { 'sql_formatter' },
    },
    formatters = {
        -- pint reads pint.json from its cwd
        pint = { cwd = util.root_file({ 'composer.json' }) },
        sql_formatter = {
            prepend_args = {
                '--config',
                '{"keywordCase": "upper", "dataTypeCase": "upper" ,"tabWidth": 4}',
            },
        },
    },
    format_on_save = {
        timeout_ms = 50000,
        lsp_format = 'fallback',
    },
})

local opts = function(tbl)
    return vim.tbl_extend('keep', { noremap = true, silent = true }, tbl)
end

vim.keymap.set('n', '<leader>fc', function()
    local bufnr = vim.api.nvim_get_current_buf()
    local formatters = vim.bo.filetype == 'php' and { 'pint' } or { 'prettierd', 'prettier' }

    -- "available" only means installed, so fall through on errors (e.g. no parser for the filetype)
    local function try(index)
        local name = formatters[index]
        if not name then
            vim.lsp.buf.format({ bufnr = bufnr })
            return
        end
        if not conform.get_formatter_info(name, bufnr).available then
            try(index + 1)
            return
        end
        conform.format({ bufnr = bufnr, formatters = { name }, quiet = true }, function(err)
            if err then
                vim.schedule(function()
                    try(index + 1)
                end)
            end
        end)
    end

    try(1)
end, opts({ desc = 'Format with prettier (php: pint), fallback to LSP' }))
