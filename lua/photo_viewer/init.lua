local M = {}

local POWERSHELL = '/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe'

-- svg is left out on purpose: it opens as text in Neovim.
local image_exts = {
    png = true,
    jpg = true,
    jpeg = true,
    gif = true,
    bmp = true,
    webp = true,
    ico = true,
    tif = true,
    tiff = true,
    avif = true,
    heic = true,
}

-- True when the path is an image and Windows PowerShell is reachable (WSL).
function M.can_open(path)
    return image_exts[vim.fn.fnamemodify(path, ':e'):lower()] == true and vim.fn.executable(POWERSHELL) == 1
end

-- Launch the image, wait for its window, then bring it in front of the terminal.
-- Windows refuses focus changes from background processes unless they sent the last
-- input, so tap 0xE8, an unassigned key. Not Alt: that puts Photos in menu mode and
-- its own shortcuts (Ctrl+W) stop working until the image is clicked.
-- A window that was already open with the same title is only used if no new one shows up.
local OPEN_IMAGE_PS = [[
$old = @(Get-Process Photos -EA 0 | ForEach-Object { $_.MainWindowHandle })
Start-Process explorer.exe -ArgumentList ([char]34 + $env:NVIM_IMAGE + [char]34) -ErrorAction Stop
Add-Type -TypeDefinition '
using System;
using System.Runtime.InteropServices;
public static class NvimWin {
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    public static void Raise(IntPtr h) {
        if (GetForegroundWindow() == h) return;
        keybd_event(0xE8, 0, 0, UIntPtr.Zero);
        keybd_event(0xE8, 0, 2, UIntPtr.Zero);
        SetForegroundWindow(h);
    }
}'
$name = $env:NVIM_IMAGE.Split('\')[-1]
$win = $null
for ($i = 0; $i -lt 40 -and -not $win; $i++) {
    Start-Sleep -Milliseconds 100
    $same = @(Get-Process Photos -EA 0 | Where-Object { $_.MainWindowTitle -ceq $name })
    $win = $same | Where-Object { $old -notcontains $_.MainWindowHandle } | Select-Object -First 1
    if (-not $win -and $i -ge 15) { $win = $same | Select-Object -First 1 }
}
if ($win) { [NvimWin]::Raise($win.MainWindowHandle) }
exit 0
]]

-- Open in the Windows default app (Photos for these extensions).
-- Goes through explorer.exe because Photos shows a "trusted source" prompt for
-- \\wsl.localhost files opened with Invoke-Item. PowerShell is only there to quote
-- the path: unquoted, explorer.exe splits it on commas. The path travels in an env
-- var (shared through WSLENV), so no file name can break or inject into the command.
function M.open(path)
    local res = vim.system({ 'wslpath', '-w', path }, { text = true }):wait()
    if res.code ~= 0 then
        vim.notify('wslpath failed: ' .. (res.stderr or ''), vim.log.levels.ERROR)
        return
    end

    local wslenv = vim.env.WSLENV
    vim.system({
        POWERSHELL,
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        OPEN_IMAGE_PS,
    }, {
        text = true,
        detach = true,
        env = {
            NVIM_IMAGE = vim.trim(res.stdout),
            WSLENV = (wslenv and wslenv ~= '' and wslenv .. ':' or '') .. 'NVIM_IMAGE',
        },
    }, function(out)
        if out.code ~= 0 then
            vim.schedule(function()
                vim.notify('Could not open image: ' .. (out.stderr or ''), vim.log.levels.ERROR)
            end)
        end
    end)
end

return M
