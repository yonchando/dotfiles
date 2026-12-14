local ok, dbms = pcall(require, 'dbms')

if not ok then
    return
end

dbms.setup({
    format = {
        on_save = true,
    },
})
