local api = require('nvim-tree.api')

local nvim_tree = require('nvim-tree')
local photo_viewer = require('photo_viewer')
local trash_undo = require('trash_undo')

-- Open node; when closing an open directory, collapse all its descendants too,
-- so re-expanding it later shows children collapsed.
local function open_or_collapse()
    local node = api.tree.get_node_under_cursor()
    if node and node.type == 'directory' and node.open then
        api.node.collapse(node)
    elseif node and node.type ~= 'directory' and photo_viewer.can_open(node.absolute_path) then
        photo_viewer.open(node.absolute_path)
    else
        api.node.open.edit()
    end
end

-- Like default <BS> (close parent), but collapses the parent recursively.
local function parent_collapse()
    local node = api.tree.get_node_under_cursor()
    if not node then
        return
    end
    local parent = node.parent
    -- skip the root (no parent) so <BS> never collapses the whole tree
    if parent and parent.parent then
        api.node.collapse(parent)
    else
        api.node.navigate.parent_close()
    end
end

local function create_relative()
    local root = api.tree.get_nodes().absolute_path -- tree root folder
    local prefix = root:gsub('/$', '') .. '/'
    local orig_input = vim.ui.input

    vim.ui.input = function(opts, on_confirm)
        vim.ui.input = orig_input

        if opts.default and vim.startswith(opts.default, prefix) then
            opts.default = './' .. opts.default:sub(#prefix + 1)
        end

        orig_input(opts, function(input)
            if input and vim.startswith(input, './') then
                input = prefix .. input:sub(3)
            end
            on_confirm(input)
        end)
    end

    api.fs.create()
    vim.ui.input = orig_input
end

-- Change tree root to the folder under cursor (parent folder for files)
-- and set the global cwd, so Telescope pickers search from there too.
local function cd_under_cursor()
    local node = api.tree.get_node_under_cursor()
    if not node or not node.absolute_path then
        return
    end

    local dir = node.type == 'directory' and node.absolute_path or vim.fn.fnamemodify(node.absolute_path, ':h')

    vim.cmd.cd(vim.fn.fnameescape(dir))
    api.tree.change_root(dir)
    -- vim.notify("cwd: " .. vim.fn.fnamemodify(dir, ":~"), vim.log.levels.INFO)
end

-- Like default `-` (root up one level), but also sets the global cwd.
local function cd_up()
    local root = api.tree.get_nodes().absolute_path
    local parent = vim.fn.fnamemodify(root:gsub('/$', ''), ':h')
    if parent == root then
        return
    end

    vim.cmd.cd(vim.fn.fnameescape(parent))
    api.tree.change_root(parent)
    -- vim.notify("cwd: " .. vim.fn.fnamemodify(parent, ":~"), vim.log.levels.INFO)
end

trash_undo.setup()

nvim_tree.setup({
    disable_netrw = true,
    view = {
        number = true,
        relativenumber = true,
    },
    renderer = {
        icons = {
            show = {
                git = false,
            },
        },
        highlight_git = 'name',
        indent_markers = {
            enable = true,
            icons = {
                corner = '└',
                edge = '│',
                item = '│',
                bottom = '─',
                none = ' ',
            },
        },
    },
    on_attach = function(bufnr)
        api.map.on_attach.default(bufnr)

        local o = function(desc)
            return { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = desc }
        end

        local builtin = require('telescope.builtin')
        vim.keymap.set('n', '<leader>fg', function()
            ---@type nvim_tree.api.Node?
            local node = api.tree.get_node_under_cursor()

            if node then
                local cwd = node.absolute_path

                if node.type == 'file' then
                    cwd = node.parent.absolute_path
                end

                builtin.live_grep({
                    cwd = cwd,
                    preview = true,
                })
            end
        end, o('Live grep on current directory'))

        vim.keymap.set('n', 'a', create_relative, o('nvim-tree: Create (relative ./)'))
        local trash = trash_undo.track(api.fs.trash)
        vim.keymap.set({ 'n', 'x' }, 'd', trash, o('nvim-tree: Trash'))
        vim.keymap.set({ 'n', 'x' }, 'D', trash, o('nvim-tree: Trash'))
        vim.keymap.set('n', 'bt', trash_undo.track(api.marks.bulk.trash), o('nvim-tree: Trash Bookmarked'))
        vim.keymap.set('n', '<A-z>', trash_undo.restore, o('nvim-tree: Restore last trash'))
        vim.keymap.set('n', 'j', 'jzz', o('nvim-tree: Down (centered)'))
        vim.keymap.set('n', 'k', 'kzz', o('nvim-tree: Up (centered)'))

        vim.keymap.set('n', '<CR>', open_or_collapse, o('Open / collapse recursively'))
        vim.keymap.set('n', 'o', open_or_collapse, o('Open / collapse recursively'))
        vim.keymap.set('n', '<2-LeftMouse>', open_or_collapse, o('Open / collapse recursively'))
        vim.keymap.set('n', '<BS>', parent_collapse, o('Close parent recursively'))
        vim.keymap.set('n', '<C-]>', cd_under_cursor, o('CD under cursor (tree root + cwd)'))
        vim.keymap.set('n', '-', cd_up, o('Up to parent (tree root + cwd)'))

        vim.keymap.set('n', '<Esc>', '<C-w>l', { buffer = bufnr })
        vim.keymap.set('n', '<Right>', ':NvimTreeResize +20<CR>', { buffer = bufnr, silent = true })
        vim.keymap.set('n', '<Left>', ':NvimTreeResize -20<CR>', { buffer = bufnr, silent = true })

        local ok, angular = pcall(require, 'angular')

        if ok then
            -- angular.nvim: ng generate in the folder under cursor
            local ng = function(schematic)
                return function()
                    angular.generate_from_tree(schematic)
                end
            end
            vim.keymap.set('n', '<leader>ng', ng(), o('ng generate (pick schematic)'))
            vim.keymap.set('n', '<leader>nC', ng('component'), o('ng g component'))
            vim.keymap.set('n', '<leader>nS', ng('service'), o('ng g service'))
            vim.keymap.set('n', '<leader>nI', ng('interface'), o('ng g interface'))
            vim.keymap.set('n', '<leader>np', ng('pipe'), o('ng g pipe'))
            vim.keymap.set('n', '<leader>nd', ng('directive'), o('ng g directive'))
        end
    end,
})

local opts = function(tbl)
    return vim.tbl_extend('keep', { noremap = true, silent = true }, tbl)
end

local nvimtreeToggle = function()
    local tree = api.tree

    if tree.is_tree_buf() then
        tree.close()
    else
        tree.open()
    end
end

vim.keymap.set('n', '<leader>gf', function()
    local file = vim.api.nvim_buf_get_name(0)

    api.tree.find_file({
        buf = file,
        open = true,
        focus = true,
    })
end, { desc = 'Go to current file in nvimtree' })

vim.keymap.set('n', '<A-1>', nvimtreeToggle, opts({ desc = 'Explorer toggle' }))
