local tree = require('nvim-treesitter')

tree.setup({
    install_dir = vim.fn.stdpath('data') .. '/site',
})

-- stylua: ignore
tree.install({
    "vim", "lua", "zsh", "bash", "regex", "vimdoc", "markdown", "markdown_inline",
    "php", "html", "css", "javascript", "typescript", "angular",
    "java", "javadoc",
    "go", "gosum", "gomod",
    "http", "json", "xml", "yaml",
})

vim.treesitter.language.register('angular', 'htmlangular')

for _, value in pairs(tree.get_installed()) do
    vim.api.nvim_create_autocmd('FileType', {
        pattern = vim.treesitter.language.get_filetypes(value),
        callback = function()
            vim.treesitter.start()
            vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end,
    })
end

local textobj = require('nvim-treesitter-textobjects')

textobj.setup({
    select = {
        selection_modes = {
            ['@parameter.outer'] = 'v',
            ['@function.outer'] = 'v',
        },
    },
})

local text_select = require('nvim-treesitter-textobjects.select')

local text_object_mapping = {
    ['af'] = '@function.outer',
    ['if'] = '@function.inner',
    ['aa'] = '@parameter.outer',
    ['ia'] = '@parameter.inner',
    ['ac'] = '@class.outer',
    ['ic'] = '@class.inner',
}

for key, value in pairs(text_object_mapping) do
    vim.keymap.set({ 'x', 'o' }, key, function()
        text_select.select_textobject(value, 'textobjects')
    end, {
        desc = 'Select ' .. value,
    })
end

local text_swap = require('nvim-treesitter-textobjects.swap')

vim.keymap.set('n', '<leader>a', function()
    text_swap.swap_next('@parameter.inner')
end)

vim.keymap.set('n', '<leader>A', function()
    text_swap.swap_previous('@parameter.outer')
end)
