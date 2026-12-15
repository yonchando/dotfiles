-- cmd, workspace (-data) and root_markers are provided by nvim-java (plugin/java.lua)
return {
    settings = {
        java = {
            codeGeneration = {
                generateComments = false,
            },
            templates = {
                fileHeader = {},
                typeComment = { ' ' },
            },
            -- static imports jdtls should suggest/auto-import (e.g. assertThat)
            completion = {
                favoriteStaticMembers = {
                    "org.assertj.core.api.Assertions.*",
                    "org.junit.jupiter.api.Assertions.*",
                    "org.junit.jupiter.api.Assumptions.*",
                    "org.mockito.Mockito.*",
                    "org.mockito.ArgumentMatchers.*",
                    "org.hamcrest.Matchers.*",
                    "org.hamcrest.MatcherAssert.*",
                },
                filteredTypes = { "com.sun.*", "java.awt.*", "jdk.*", "sun.*" },
            },
            configuration = {
                updateBuildConfiguration = "automatic",
            },
        },
    },
}
