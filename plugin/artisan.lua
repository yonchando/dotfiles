local ok, artisan = pcall(require, 'artisan')

if not ok then
    return
end

local keymaps = {
    {
        '<leader>la',
        function()
            artisan.pick()
        end,
        'Artisan: pick a command',
    },
    { '<leader>lo', artisan.toggle, 'Artisan: toggle output' },
    {
        '<leader>lm',
        function()
            artisan.pick('make:')
        end,
        'Artisan: make',
    },
    {
        '<leader>lr',
        function()
            artisan.run('route:list')
        end,
        'Artisan: list routes',
    },
    {
        '<leader>lt',
        function()
            artisan.run('tinker')
            if vim.bo.buftype == 'terminal' then
                vim.cmd.startinsert()
            end
        end,
        'Artisan: tinker',
    },
}

for _, map in ipairs(keymaps) do
    vim.keymap.set('n', map[1], map[2], { silent = true, desc = map[3] })
end
