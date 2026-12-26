-- laravel-ide-helper: generate the helper files intelephense reads, only when they are out of date.
local M = {}

local PACKAGE = 'barryvdh/laravel-ide-helper'
-- a command can wait on a service that is down (database, Redis)
local TIMEOUT = 60000

---@class IdeHelperCommand
---@field args string[] artisan arguments
---@field output string generated file
---@field inputs string[] files or folders the output depends on

---@type IdeHelperCommand[]
local commands = {
    {
        args = { 'ide-helper:generate', 'vendor/_ide_helper.php' },
        output = 'vendor/_ide_helper.php',
        inputs = { 'composer.lock' },
    },
    {
        args = { 'ide-helper:models', '--nowrite', '--filename=vendor/_ide_helper_models.php' },
        output = 'vendor/_ide_helper_models.php',
        inputs = { 'composer.lock', 'app/Models', 'database/migrations' },
    },
    {
        args = { 'ide-helper:meta', '--filename=vendor/.phpstorm.meta.php' },
        output = 'vendor/.phpstorm.meta.php',
        inputs = { 'composer.lock', 'app/Providers' },
    },
}

local running = {} ---@type table<string, true>

---@param path string
---@return integer seconds, 0 when missing
local function mtime(path)
    local stat = vim.uv.fs_stat(path)
    return stat and stat.mtime.sec or 0
end

-- Newest change in a file or folder. Folders count too: their time changes when a file is deleted.
---@param path string
---@return integer
local function newest(path)
    local time = mtime(path)
    if vim.fn.isdirectory(path) == 1 then
        for name in vim.fs.dir(path, { depth = math.huge }) do
            time = math.max(time, mtime(vim.fs.joinpath(path, name)))
        end
    end
    return time
end

-- Last successful run. Not the output's own time, as a command may leave an unchanged file alone.
---@param root string
---@param command IdeHelperCommand
---@return string
local function stamp_path(root, command)
    local name = vim.fn.sha256(root):sub(1, 16) .. '-' .. command.args[1]:gsub(':', '-')
    return vim.fs.joinpath(vim.fn.stdpath('state'), 'laravel-ide-helper', name)
end

---@param root string
---@param command IdeHelperCommand
---@return boolean
local function outdated(root, command)
    local stamp = mtime(stamp_path(root, command))
    if stamp == 0 or mtime(vim.fs.joinpath(root, command.output)) == 0 then
        return true
    end
    for _, input in ipairs(command.inputs) do
        if newest(vim.fs.joinpath(root, input)) >= stamp then
            return true
        end
    end
    return false
end

---@param root string
---@return boolean
local function has_package(root)
    local file = io.open(vim.fs.joinpath(root, 'composer.json'), 'r')
    if not file then
        return false
    end
    local content = file:read('*a')
    file:close()
    local ok, composer = pcall(vim.json.decode, content)
    if not ok or type(composer) ~= 'table' then
        return false
    end
    return (composer['require'] or {})[PACKAGE] ~= nil or (composer['require-dev'] or {})[PACKAGE] ~= nil
end

---@param root string
---@param force? boolean run every command, even when up to date
function M.generate(root, force)
    if running[root] then
        return
    end
    if not has_package(root) then
        if force then
            vim.notify(PACKAGE .. ' is not installed in ' .. root, vim.log.levels.WARN)
        end
        return
    end

    local queue = vim.tbl_filter(function(command)
        return force or outdated(root, command)
    end, commands)
    if #queue == 0 then
        return
    end
    running[root] = true
    local changed = false

    local function run(index)
        local command = queue[index]
        if not command then
            running[root] = nil
            -- restart intelephense so it indexes the generated helper files
            if changed and next(vim.lsp.get_clients({ name = 'intelephense' })) then
                vim.cmd('lsp restart intelephense')
            end
            return
        end

        local started = os.time()
        local name = command.args[1]
        local cmd = vim.list_extend({ 'php', 'artisan' }, command.args)
        vim.system(
            cmd,
            { cwd = root, text = true, timeout = TIMEOUT },
            vim.schedule_wrap(function(result)
                if result.code == 0 then
                    changed = true
                    local stamp = stamp_path(root, command)
                    vim.fn.mkdir(vim.fs.dirname(stamp), 'p')
                    vim.fn.writefile({}, stamp)
                    -- a change made during the run is newer than the stamp
                    vim.uv.fs_utime(stamp, started, started)
                    vim.notify(name .. ' completed', vim.log.levels.INFO)
                elseif result.code == 124 then
                    vim.notify(name .. ' timed out, is the database or Redis down?', vim.log.levels.WARN)
                else
                    vim.notify(name .. ' failed: ' .. (result.stderr or ''), vim.log.levels.ERROR)
                end
                run(index + 1)
            end)
        )
    end

    run(1)
end

function M.setup()
    local checked = {} ---@type table<string, true>

    vim.api.nvim_create_autocmd('LspAttach', {
        group = vim.api.nvim_create_augroup('LaravelIdeHelper', { clear = true }),
        callback = function(args)
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            local root = client and client.name == 'laravel_lsp' and client.root_dir
            if root and not checked[root] then
                checked[root] = true
                M.generate(root)
            end
        end,
    })

    vim.api.nvim_create_user_command('LaravelIdeHelper', function()
        local root = vim.fs.root(0, 'artisan') or vim.fs.root(vim.fn.getcwd(), 'artisan')
        if not root then
            vim.notify('Not inside a Laravel project', vim.log.levels.WARN)
            return
        end
        M.generate(root, true)
    end, { desc = 'Laravel: regenerate all ide-helper files' })
end

return M
