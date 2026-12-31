local cmp = require('blink.cmp')
cmp.build():pwait()

local function show_lsp(c)
    return c.show({
        providers = { 'lsp', 'path' },
    })
end

cmp.setup({
    cmdline = { enabled = true },

    completion = {
        keyword = { range = 'prefix' },

        accept = { auto_brackets = { enabled = false } },

        list = { selection = { preselect = false, auto_insert = true } },

        menu = {
            auto_show = true,

            ---@diagnostic disable-next-line: missing-fields
            draw = {
                columns = {
                    { 'kind_icon', 'kind', gap = 1 },
                    { 'label', gap = 1 },
                    { 'source_name' },
                },
                components = {
                    label = {
                        text = function(ctx)
                            return require('colorful-menu').blink_components_text(ctx)
                        end,
                        highlight = function(ctx)
                            return require('colorful-menu').blink_components_highlight(ctx)
                        end,
                    },
                },
            },
        },

        documentation = {
            auto_show = true,
            auto_show_delay_ms = 500,
        },
    },

    sources = {
        default = { 'lazydev', 'lsp', 'path', 'buffer' },
        per_filetype = {
            sql = { 'snippets', 'dadbod', 'buffer' },
        },
        providers = {
            lazydev = {
                name = 'LazyDev',
                module = 'lazydev.integrations.blink',
                score_offset = 100,
            },
            dadbod = { name = 'Dadbod', module = 'vim_dadbod_completion.blink' },
        },
    },

    snippets = { preset = 'luasnip' },

    keymap = {
        preset = 'default',
        ['<C-Space>'] = { show_lsp },
        ['<C-@>'] = { show_lsp },
        ['<C-j>'] = {
            function(c)
                return c.show({
                    providers = { 'snippets' },
                })
            end,
        },
    },

    fuzzy = { implementation = 'prefer_rust_with_warning' },
})
