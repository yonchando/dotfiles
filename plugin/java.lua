-- Render Javadoc comments like Markdown, the cursor line shows the original source.
-- render-markdown.nvim calls parse_javadoc for each `/** */` comment and handles the rest.
local ENTITIES = {
    lt = '<',
    gt = '>',
    amp = '&',
    quot = '"',
    apos = "'",
    nbsp = ' ',
    copy = '©',
    hellip = '…',
    mdash = '—',
    ndash = '–',
    larr = '←',
    rarr = '→',
    le = '≤',
    ge = '≥',
    ne = '≠',
    times = '×',
}

local TAG_ICONS = {
    param = '󰀫 ',
    ['return'] = '󰌑 ',
    throws = '󰀦 ',
    exception = '󰀦 ',
    deprecated = '󰀦 ',
    see = '󰌹 ',
}

-- HTML tags that are only hidden
local HIDDEN = { p = true, br = true, ul = true, ol = true, div = true }

-- HTML tags that highlight the text up to their closing tag
local STYLED = {
    b = '@markup.strong',
    strong = '@markup.strong',
    i = '@markup.italic',
    em = '@markup.italic',
    code = 'RenderMarkdownCodeInline',
    a = 'RenderMarkdownLink',
    pre = 'RenderMarkdownCode',
}
for level = 1, 6 do
    STYLED['h' .. level] = 'RenderMarkdownH' .. level
end

---@param name string
---@return string?
local function entity(name)
    local hex, dec = name:match('^#[xX](%x+)$'), name:match('^#(%d+)$')
    local code = hex and tonumber(hex, 16) or tonumber(dec)
    if not code then
        return ENTITIES[name]
    end
    if code < 32 or code > 0x10FFFF then
        return nil
    end
    -- conceal only accepts printable characters, strtrans changes the others
    local char = vim.fn.nr2char(code)
    return vim.fn.strtrans(char) == char and char or nil
end

---@param ctx render.md.handler.Context
---@return render.md.Mark[]
local function parse_javadoc(ctx)
    local marks = {} ---@type render.md.Mark[]
    local first, first_col, last, last_col = ctx.root:range()
    local lines = vim.api.nvim_buf_get_lines(ctx.buf, first, last + 1, false)
    if not lines[1] or lines[1]:sub(first_col + 1, first_col + 3) ~= '/**' then
        return marks -- `///` comments are Markdown already
    end

    ---@param row integer
    ---@param col integer
    ---@param opts render.md.mark.Opts
    local function mark(row, col, opts)
        marks[#marks + 1] = { conceal = true, start_row = row, start_col = col, opts = opts }
    end

    ---@param row integer
    ---@param from integer
    ---@param to integer
    ---@param char? string
    local function hide(row, from, to, char)
        if from < to then
            mark(row, from, { end_row = row, end_col = to, conceal = char or '', hl_group = char and '@comment' })
        end
    end

    ---@param row integer
    ---@param col integer
    ---@param text string
    ---@param hl string
    local function icon(row, col, text, hl)
        mark(row, col, { virt_text = { { text, hl } }, virt_text_pos = 'inline' })
    end

    -- Text of each row without the comment delimiters: { start col, end col }
    local content = {} ---@type table<integer, [integer, integer]>
    for i, line in ipairs(lines) do
        local row, from, to = first + i - 1, 0, #line
        if row == last then
            to = vim.endswith(line:sub(1, last_col), '*/') and last_col - 2 or math.min(last_col, to)
        end
        if row == first then
            from = first_col + 3
            hide(row, first_col, first_col + 1, ' ')
            hide(row, first_col + 1, first_col + 2, '▎')
            hide(row, first_col + 2, from)
        else
            local star = line:match('^%s*()%*')
            if star then
                hide(row, star - 1, star, '▎')
                from = star
            end
        end
        if row == last then
            hide(row, math.max(to, from), last_col)
        end
        content[row] = { from, math.max(from, to) }
    end

    -- Call fn for the part of the range on each row, so no mark is longer than one line
    ---@param range integer[]
    ---@param fn fun(row: integer, from: integer, to: integer)
    local function each_row(range, fn)
        for row = math.max(range[1], first), math.min(range[3], last) do
            local from, to = content[row][1], content[row][2]
            if row == range[1] then
                from = math.max(from, range[2])
            end
            if row == range[3] then
                to = math.min(to, range[4])
            end
            if from < to then
                fn(row, from, to)
            end
        end
    end

    ---@param range integer[]
    local function hide_range(range)
        each_row(range, hide)
    end

    ---@param range integer[]
    ---@param hl string
    local function highlight(range, hl)
        each_row(range, function(row, from, to)
            local text = lines[row - first + 1]:sub(from + 1, to)
            from, to = from + #text:match('^%s*'), to - #text:match('%s*$')
            if from < to then
                mark(row, from, { end_row = row, end_col = to, hl_group = hl })
            end
        end)
    end

    local block = {} ---@type table<integer, true> rows inside <pre> or {@snippet}
    ---@param from integer
    ---@param to integer
    local function add_block(from, to)
        for row = from, to do
            if not block[row] then
                block[row] = true
                mark(row, content[row][1], {
                    end_row = row + 1,
                    end_col = 0,
                    hl_group = STYLED.pre,
                    hl_eol = true,
                })
            end
        end
    end

    -- Code is masked, so HTML inside it is not changed: {@code List<String>}
    local masked = {} ---@type table<integer, string>
    for row, cols in pairs(content) do
        masked[row] = lines[row - first + 1]:sub(cols[1] + 1, cols[2])
    end
    ---@param range integer[]
    local function mask(range)
        each_row(range, function(row, from, to)
            local start, text = content[row][1], masked[row]
            masked[row] = text:sub(1, from - start) .. ('\1'):rep(to - from) .. text:sub(to - start + 1)
        end)
    end

    ---@param node TSNode
    ---@return integer[]
    local function range_of(node)
        return { node:range() }
    end

    ---@param node TSNode
    ---@return table<string, TSNode>
    local function children(node)
        local result = {}
        for child in node:iter_children() do
            result[child:type()] = result[child:type()] or child
        end
        return result
    end

    local code = {} ---@type integer[][] inline code, highlighted once all blocks are known
    local block_tags = {} ---@type TSNode[]

    ---@param node TSNode
    local function inline_tag(node)
        local kind, parts, range = node:type(), children(node), range_of(node)
        local row, col, end_row, end_col = unpack(range)
        local name_end = { parts.tag_name:end_() }

        -- Hide `{@tag ` and `}`, highlight what is left
        ---@param start integer[]
        local function unwrap(start)
            hide_range({ row, col - 1, start[1], start[2] })
            hide_range({ end_row, end_col, end_row, end_col + 1 })
            return { start[1], start[2], end_row, end_col }
        end

        if kind == 'link_tag' or kind == 'link_plain_tag' or kind == 'linkplain_tag' then
            local reference, label = parts.reference, parts.description
            if not reference then
                return
            end
            mask(range_of(reference))
            if label and vim.trim(vim.treesitter.get_node_text(label, ctx.buf)) ~= '' then
                highlight(unwrap({ label:start() }), 'RenderMarkdownLink')
                return
            end
            highlight(unwrap({ reference:start() }), 'RenderMarkdownLink')
            each_row(range_of(reference), function(r, from, to)
                local hash = lines[r - first + 1]:sub(from + 1, to):find('#', 1, true)
                if hash then
                    -- `#name` -> `name`, `Type#name` -> `Type.name`
                    local at = from + hash - 1
                    hide(r, at, at + 1, hash > 1 and '.' or nil)
                end
            end)
        elseif kind == 'snippet_tag' then
            mask(range)
            add_block(row, end_row)
            local text = lines[row - first + 1]
            local colon = text:match('.*():%s*$')
            hide(row, col - 1, colon and colon > col and colon or name_end[2])
            hide_range({ end_row, end_col, end_row, end_col + 1 })
        elseif kind == 'code_tag' or kind == 'value_tag' or kind == 'literal_tag' then
            mask(range)
            local text = lines[name_end[1] - first + 1]
            local start = { name_end[1], name_end[2] + #text:match('^%s*', name_end[2] + 1) }
            if start[1] == end_row and start[2] >= end_col then
                return -- nothing to show: {@value}
            end
            local inner = unwrap(start)
            if kind ~= 'literal_tag' then
                code[#code + 1] = inner
            end
        end
    end

    ---@param node TSNode
    local function walk(node)
        for child in node:iter_children() do
            if child:named() and vim.endswith(child:type(), '_tag') and children(child).tag_name then
                local row, col = child:start()
                if lines[row - first + 1]:sub(col, col) == '{' then
                    inline_tag(child)
                else
                    block_tags[#block_tags + 1] = child
                    if children(child).type_parameter then
                        -- @param <T>
                        local r, from, _, to = children(child).type_parameter:range()
                        mask({ r, from - 1, r, to + 1 })
                    end
                end
            end
            walk(child)
        end
    end
    walk(ctx.root)

    -- HTML, searched in one string as a tag can be on more than one line
    local text, offsets = '', {} ---@type string, integer[]
    for row = first, last do
        offsets[row] = #text
        text = text .. masked[row] .. '\n'
    end
    ---@param from integer first byte, 1-based
    ---@param to integer byte after the last one
    ---@return integer[]
    local function range_at(from, to)
        local result = {}
        for _, pos in ipairs({ from - 1, to - 1 }) do
            local row = last
            while row > first and offsets[row] > pos do
                row = row - 1
            end
            result[#result + 1] = row
            result[#result + 1] = pos - offsets[row] + content[row][1]
        end
        return result
    end

    local lists = {} ---@type { ordered: boolean, n: integer }[]
    local open = {} ---@type table<string, { from: integer, to: integer, attrs: string }[]>
    for from, slash, name, attrs, to in text:gmatch('()<(/?)(%a%w*)([^<>]*)>()') do
        name = name:lower()
        local range = range_at(from, to)
        if name == 'ul' or name == 'ol' then
            if slash == '' then
                lists[#lists + 1] = { ordered = name == 'ol', n = 0 }
            else
                table.remove(lists)
            end
        end
        if HIDDEN[name] then
            hide_range(range)
        elseif name == 'li' then
            hide_range(range)
            if slash == '' then
                local list = lists[#lists] or { n = 0 }
                list.n = list.n + 1
                icon(range[1], range[2], list.ordered and list.n .. '. ' or '● ', 'RenderMarkdownBullet')
            end
        elseif STYLED[name] then
            open[name] = open[name] or {}
            if slash == '' then
                table.insert(open[name], { from = from, to = to, attrs = attrs })
            else
                -- without an opening tag it is not HTML, leave as is
                local start = table.remove(open[name])
                if start then
                    local start_range = range_at(start.from, start.to)
                    hide_range(start_range)
                    hide_range(range)
                    local inner = range_at(start.to, from)
                    if name == 'pre' then
                        add_block(start_range[1], range[3])
                    elseif name == 'code' then
                        code[#code + 1] = inner
                    elseif name ~= 'a' then
                        highlight(inner, STYLED[name])
                    elseif start.attrs:find('href') then
                        icon(start_range[1], start_range[2], '󰌹 ', STYLED.a)
                        highlight(inner, STYLED.a)
                    end
                end
            end
        end
    end
    for from, name, to in text:gmatch('()&(#?%w+);()') do
        local char = entity(name)
        if char then
            local range = range_at(from, to)
            hide(range[1], range[2], range[4], char)
        end
    end

    for _, range in ipairs(code) do
        if not block[range[1]] then
            highlight(range, STYLED.code)
        end
    end

    -- @param, @return, @throws, ...
    for _, node in ipairs(block_tags) do
        local parts = children(node)
        local row, col, _, end_col = parts.tag_name:range()
        -- the node can start with a space: `/** @return x */`
        col = col + #lines[row - first + 1]:match('^%s*', col + 1)
        -- annotations in a <pre> without {@code} look like block tags
        if not block[row] then
            local name = lines[row - first + 1]:sub(col + 2, end_col)
            hide(row, col, col + 1)
            icon(row, col, TAG_ICONS[name] or '󰓹 ', '@keyword')
            for _, hl in ipairs({ '@keyword', '@markup.strong' }) do
                mark(row, col + 1, { end_row = row, end_col = end_col, hl_group = hl })
            end
            local value = parts.identifier or parts.type_parameter or parts.type
            if value then
                highlight(range_of(value), STYLED.code)
            elseif parts.reference then
                highlight(range_of(parts.reference), STYLED.a)
            end
        end
    end
    return marks
end

require('render-markdown').setup({
    file_types = { 'markdown', 'java' },
    custom_handlers = { javadoc = { parse = parse_javadoc } },
    -- the builtin handler would hide <!-- --> inside {@code}
    overrides = { filetype = { java = { html = { enabled = false } } } },
})

local mason = vim.fn.stdpath('data') .. '/mason/packages'

local paths = {
    -- root dir containing plugins/ and config_linux/
    jdtls = mason .. '/jdtls',
    lombok = mason .. '/jdtls/lombok.jar',
    jdk = '/usr/lib/jvm/default',
}

local missing = {}
for name, path in pairs(paths) do
    if not vim.uv.fs_stat(path) then
        table.insert(missing, name .. ' (' .. path .. ')')
    end
end

if next(missing) then
    return
end

local optional = {
    spring_boot_tools = mason .. '/vscode-spring-boot-tools/extension',
    java_test = mason .. '/java-test/extension',
    java_debug_adapter = mason .. '/java-debug-adapter/extension',
}

-- Newer vscode-spring-boot-tools ship a runnable jar + lib/ instead of the exploded
-- BOOT-INF/ layout the pinned spring-boot.nvim expects, and nvim-java has no option to
-- pass a custom command, so inject it into spring_boot.setup().
local spring_boot_jar = vim.fn.glob(optional.spring_boot_tools .. '/language-server/*-exec.jar', true, true)[1]
if spring_boot_jar then
    local spring_boot = require('spring_boot')
    local spring_boot_setup = spring_boot.setup

    spring_boot.setup = function(opts)
        return spring_boot_setup(vim.tbl_deep_extend('keep', opts or {}, {
            server = {
                cmd = {
                    paths.jdk .. '/bin/java',
                    '-XX:TieredStopAtLevel=1',
                    '-Xmx1G',
                    '-XX:+UseZGC',
                    '-Dsts.lsp.client=vscode',
                    '-Dsts.log.file=/dev/null',
                    -- keep logs off stdout, which carries the LSP protocol
                    '-Dspring.profiles.active=file-logging',
                    '-Dlogging.file.name=/dev/null',
                    '-Dlogging.level.root=warn',
                    '-jar',
                    spring_boot_jar,
                },
            },
        }))
    end
end

require('java').setup({
    jdtls = {
        path = paths.jdtls,
        auto_install = false,
    },
    lombok = {
        path = paths.lombok,
        auto_install = false,
    },
    java_test = {
        enable = vim.uv.fs_stat(optional.java_test) ~= nil,
        path = optional.java_test,
    },
    java_debug_adapter = {
        enable = vim.uv.fs_stat(optional.java_debug_adapter) ~= nil,
        path = optional.java_debug_adapter,
    },
    spring_boot_tools = {
        enable = vim.uv.fs_stat(optional.spring_boot_tools) ~= nil,
        path = optional.spring_boot_tools,
        auto_install = false,
    },
    jdk = {
        path = paths.jdk,
        auto_install = false,
    },
})

-- jdtls asks for classpath listening as soon as it is ready, often before spring-boot has
-- initialized. The plugin then reports "Client not found: spring-boot" and never retries,
-- so wait for the client to attach. Must run after setup(), which registers the original.
if package.loaded['spring_boot.launch'] then
    vim.lsp.commands['vscode-spring-boot.ls.start'] = function()
        local launch = require('spring_boot.launch')

        if next(vim.lsp.get_clients({ name = 'spring-boot' })) then
            launch.enable_classpath_listening()
            return {}
        end

        vim.api.nvim_create_autocmd('LspAttach', {
            group = vim.api.nvim_create_augroup('spring_boot_classpath', { clear = true }),
            callback = function(args)
                local client = vim.lsp.get_client_by_id(args.data.client_id)
                if client and client.name == 'spring-boot' then
                    launch.enable_classpath_listening()
                    return true
                end
            end,
        })
        return {}
    end
end
