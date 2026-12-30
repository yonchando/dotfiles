local ok, dbms = pcall(require, 'dbms')

if not ok then
    return
end

dbms.setup({
    format = {
        on_save = true,
    },
})

vim.keymap.set('n', '<A-2>', function()
    vim.cmd('Dbms')
end)
