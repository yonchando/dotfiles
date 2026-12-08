local ok, http = pcall(require, 'http-nvim')

if ok then
    vim.notify('loading http-nvim: ')
    local keymaps = {
        {
            keymap = '<leader>ho',
            cmd = http.open,
            desc = 'Http open panel',
        },
        {
            keymap = '<leader>hre',
            cmd = http.run_last,
            desc = 'Http run last request',
        },
        {
            keymap = '<leader>hrl',
            cmd = http.preview_last,
            desc = 'Http preview last request',
        },
        {
            keymap = '<leader>hco',
            cmd = http.show_cookies,
            desc = 'Http show cookies',
        },
        {
            keymap = '<leader>hcc',
            cmd = http.clear_cookies,
            desc = 'Http clear cookies',
        },
    }

    for _, value in pairs(keymaps) do
        vim.keymap.set('n', value.keymap, value.cmd, {
            desc = value.desc,
        })
    end
end
