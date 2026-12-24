local build = "202612181942"
local files = {
    ["jdtls.tar.gz"] = 'https://www.eclipse.org/downloads/download.php?file=/jdtls/snapshots/jdt-language-server-{{ version | strip_prefix "v" }}-' .. build .. ".tar.gz",
    ["lombok.jar"] = "https://projectlombok.org/downloads/lombok.jar",
}
return {
    schema = "registry+v1",
    name = "jdtls",
    description = "Java language server.",
    homepage = "https://github.com/eclipse/eclipse.jdt.ls",
    licenses = { "EPL-2.0" },
    languages = { "Java" },
    categories = { "LSP" },
    source = {
        id = "pkg:generic/eclipse/eclipse.jdt.ls@v1.65.0",
        download = {
            { target = { "darwin_x64", "darwin_arm64" }, files = files, config = "config_mac/" },
            { target = "linux", files = files, config = "config_linux/" },
            { target = "win", files = files, config = "config_win/" },
        },
    },
    schemas = { lsp = "vscode:https://raw.githubusercontent.com/redhat-developer/vscode-java/master/package.json" },
    bin = { jdtls = "python:bin/jdtls" },
    share = {
        ["jdtls/lombok.jar"] = "lombok.jar",
        ["jdtls/plugins/"] = "plugins/",
        ["jdtls/plugins/org.eclipse.equinox.launcher.jar"] = "plugins/org.eclipse.equinox.launcher_1.8.0.v20260804-1928.jar",
        ["jdtls/config/"] = "{{source.download.config}}",
    },
    neovim = { lspconfig = "jdtls" },
}
