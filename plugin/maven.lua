local ok, maven = pcall(require, 'maven')

if ok then
    maven.setup()

    vim.keymap.set('n', '<leader>mm', function()
        vim.cmd('Maven')
    end)

    vim.keymap.set('n', '<leader>mr', function()
        vim.cmd('MavenExec')
    end)

    vim.keymap.set('n', '<leader>mt', function()
        vim.cmd('MavenTest')
    end)

    vim.keymap.set('n', '<leader>mf', function()
        vim.cmd('MavenFavorites')
    end)

    -- same call :MavenExec makes; delete the console buffer (:bd) to stop the app
    vim.keymap.set('n', '<leader>ms', function()
        require('maven.utils.console').execute_command('mvn', { 'spring-boot:run' }, true)
    end, { desc = 'Maven spring-boot:run' })
end
