-- mason
require("mason").setup({
    -- first match wins: our registry pins jdtls
    registries = {
        "lua:chando.mason-registry",
        "github:mason-org/mason-registry",
    },
    ui = {
        icons = {
            package_installed = "✓",
            package_pending = "➜",
            package_uninstalled = "✗"
        }
    }
})
require("mason-lspconfig").setup({
    automatic_enable = true,
    ensure_installed = {
        "vimls",
        "lua_ls",
        "stylua",
    }
})

local registry = require("mason-registry")

local ensure_installed = {}

for _, v in ipairs({ "prettierd" }) do
    if not registry.is_installed(v) then
        table.insert(ensure_installed, v)
    end
end

if next(ensure_installed) then
    vim.api.nvim_cmd({
        cmd = "MasonInstall",
        args = ensure_installed
    }, {})
end

vim.api.nvim_create_autocmd("FileType", {
    pattern = 'lua',
    once = true,
    callback = function()
        vim.cmd("packadd lazydev.nvim")

        -- lazydev
        require("lazydev").setup({
            library = {
                {
                    path = "${3rd}/luv/library",
                    words = { "vim%.uv" }
                },
                {
                    path = "nui.nvim",
                    mods = { "nui" }
                }
            }
        })
    end
})

-- angularls: add the completion flags the VS Code extension passes by default.
-- Set here because nvim-lspconfig's lsp/angularls.lua overrides cmd from our lsp/angularls.lua.
-- Its cmd builds the argv (probe locations, angularCoreVersion) and starts the server itself,
-- so the flags are appended when it calls vim.lsp.rpc.start
local angular_cmd = vim.lsp.config.angularls.cmd

if type(angular_cmd) == "function" then
    vim.lsp.config("angularls", {
        cmd = function(dispatchers, config)
            local rpc_start = vim.lsp.rpc.start
            vim.lsp.rpc.start = function(argv, ...)
                return rpc_start(vim.list_extend(argv, {
                    "--includeCompletionsWithSnippetText",
                    "--includeAutomaticOptionalChainCompletions",
                }), ...)
            end

            local ok, result = pcall(angular_cmd, dispatchers, config)
            vim.lsp.rpc.start = rpc_start

            if not ok then
                error(result, 0)
            end

            return result
        end,
    })
end

-- php folding from intelephense (overrides treesitter foldexpr)
vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("IntelephenseFold", { clear = true }),
    callback = function(args)
        local client = vim.lsp.get_client_by_id(args.data.client_id)
        if not client or client.name ~= "intelephense" or not client:supports_method("textDocument/foldingRange") then
            return
        end

        for _, win in ipairs(vim.fn.win_findbuf(args.buf)) do
            vim.wo[win][0].foldmethod = "expr"
            vim.wo[win][0].foldexpr = "v:lua.vim.lsp.foldexpr()"
        end
    end
})

-- laravel ide-helper
require("chando.ide-helper").setup()
