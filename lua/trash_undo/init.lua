-- Undo for nvim-tree's trash. Restores straight from the freedesktop.org trash
-- folders, because `gio trash --restore` needs gvfs, which WSL doesn't have.
local M = {}

---@class trash_undo.Entry
---@field path string original location
---@field file string trashed file or folder
---@field info string matching .trashinfo file

---Trash operations of this session, oldest first; one key press is one batch.
---@type trash_undo.Entry[][]
local history = {}

---@type trash_undo.Entry[]
local batch = {}
local batch_started = ''

local function exists(path)
    return vim.uv.fs_lstat(path) ~= nil
end

---Trash folders that may hold `path`, with the folder their relative paths start from.
---@param path string
---@return { dir: string, top: string }[]
local function trash_dirs(path)
    local data_home = vim.env.XDG_DATA_HOME
    if not data_home or data_home == '' then
        data_home = vim.fs.joinpath(vim.uv.os_homedir(), '.local/share')
    end

    local dirs = { { dir = vim.fs.joinpath(data_home, 'Trash'), top = '/' } }
    -- other mounts (e.g. /mnt/c) keep their own trash at the mount root
    local uid = vim.uv.getuid()
    for top in vim.fs.parents(path) do
        table.insert(dirs, { dir = vim.fs.joinpath(top, '.Trash', tostring(uid)), top = top })
        table.insert(dirs, { dir = vim.fs.joinpath(top, '.Trash-' .. uid), top = top })
    end
    return dirs
end

---Newest trash entry for `path` made since the current batch started.
---@param path string
---@return trash_undo.Entry?
local function find_entry(path)
    -- a mount's trash stores paths with symlinks resolved
    local parent = vim.fs.dirname(path)
    local real = vim.fs.joinpath(vim.uv.fs_realpath(parent) or parent, vim.fs.basename(path))

    local newest, newest_date
    for _, trash in ipairs(trash_dirs(real)) do
        local info_dir = vim.fs.joinpath(trash.dir, 'info')
        for name in vim.fs.dir(info_dir) do
            local info = vim.fs.joinpath(info_dir, name)
            local ok, lines = pcall(vim.fn.readfile, info, '', 3)
            local text = ok and table.concat(lines, '\n') or ''
            local original = text:match('\nPath=([^\n]*)')
            local date = text:match('\nDeletionDate=([^\n]*)')

            if original and date and date >= batch_started and (not newest or date > newest_date) then
                original = vim.uri_decode(original)
                if not vim.startswith(original, '/') then
                    original = vim.fs.joinpath(trash.top, original)
                end
                if original == path or original == real then
                    local file = vim.fs.joinpath(trash.dir, 'files', (name:gsub('%.trashinfo$', '')))
                    newest, newest_date = { path = path, file = file, info = info }, date
                end
            end
        end
    end
    return newest
end

---Remember a path nvim-tree just removed. Permanent deletes have no trash entry and are ignored.
---@param path string
local function record(path)
    local entry = find_entry(path)
    if not entry then
        return
    end
    if #batch == 0 then
        table.insert(history, batch)
    end
    table.insert(batch, entry)
end

---@param entry trash_undo.Entry
---@return string? error
local function restore_entry(entry)
    if exists(entry.path) then
        return 'already exists'
    end
    if not exists(entry.file) then
        return 'no longer in the trash'
    end
    vim.fn.mkdir(vim.fs.dirname(entry.path), 'p')
    local ok, err = vim.uv.fs_rename(entry.file, entry.path)
    if not ok then
        return err
    end
    vim.uv.fs_unlink(entry.info)
end

---Wrap an nvim-tree trash action so everything it trashes is restored together.
---@param action function
---@return function
function M.track(action)
    return function()
        batch = {}
        batch_started = os.date('%Y-%m-%dT%H:%M:%S') --[[@as string]]
        action()
    end
end

---Restore the last trash operation; repeat to go further back.
function M.restore()
    local last = table.remove(history)
    if not last then
        vim.notify('Nothing to restore from the trash', vim.log.levels.INFO)
        return
    end
    -- late trash jobs of this batch must start a new history item
    batch = {}

    local restored, failed = {}, {}
    for _, entry in ipairs(last) do
        local ok, err = pcall(restore_entry, entry)
        if ok and not err then
            table.insert(restored, entry.path)
        else
            table.insert(failed, entry)
            vim.notify(('Could not restore %s: %s'):format(entry.path, err), vim.log.levels.WARN)
        end
    end

    -- keep what could still be restored once the conflict is gone
    failed = vim.tbl_filter(function(entry)
        return exists(entry.file)
    end, failed)
    if #failed > 0 then
        table.insert(history, failed)
    end

    if #restored > 0 then
        local api = require('nvim-tree.api')
        api.tree.reload()
        api.tree.find_file({ buf = restored[1] })
        vim.notify(
            #restored == 1 and 'Restored ' .. vim.fn.fnamemodify(restored[1], ':~:.')
                or ('Restored %d items'):format(#restored),
            vim.log.levels.INFO
        )
    end
end

function M.setup()
    local events = require('nvim-tree.api').events
    events.subscribe(events.Event.FileRemoved, function(data)
        record(data.fname)
    end)
    events.subscribe(events.Event.FolderRemoved, function(data)
        record(data.folder_name)
    end)
end

return M
