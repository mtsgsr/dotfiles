return {
  {
    "folke/tokyonight.nvim",
    opts = {
      style = "night",
      on_highlights = function(hl, c)
        hl["GitSignsAdd"] = { fg = "#73c991" }
        hl["NeoTreeFileName"] = { fg = "#cccccc" }
        hl["NeoTreeDirectoryName"] = { fg = "#cccccc" }
        hl["NeoTreeGitUntracked"] = { fg = "#73c991" }
        hl["NeoTreeGitAdded"] = { fg = c.green }
        hl["NeoTreeGitModified"] = { fg = "#c2c06f" }
        hl["@operator"] = { fg = c.red }
        hl["@string"] = { fg = c.yellow }
        hl["@comment"] = { fg = "#6B737C" }
        hl["@variable"] = { fg = "#dddddd" }
        hl["@variable.parameter"] = { fg = c.fg }
        hl["@variable.member"] = { fg = c.cyan }
        hl["@type"] = { fg = "#dddddd" }
        hl["@type.builtin"] = { fg = c.cyan }
        hl["@tag.tsx"] = { fg = c.cyan }
        hl["@tag.builtin"] = { fg = c.yellow }
        hl["@tag.attribute"] = { fg = "#b392f0" }
        hl["@tag.delimiter.tsx"] = { fg = "#dddddd" }
        hl["@keyword"] = { fg = c.red }
        hl["@keyword.import"] = { fg = c.red }
        hl["@keyword.function"] = { fg = c.red }
        hl["@keyword.return"] = { fg = c.red }
        hl["@keyword.conditional"] = { fg = c.red }
        hl["@lsp.type.variable"] = { fg = c.cyan }
        hl["@lsp.type.type"] = { fg = "#b392f0" }
        hl["@lsp.type.parameter"] = { fg = "#dddddd" }
        hl["@lsp.type.property"] = { fg = c.fg }
        hl["@lsp.type.function"] = { fg = "#b392f0" }
        hl["@lsp.typemod.method.defaultLibrary"] = { fg = "#b392f0" }
        hl["@punctuation.bracket"] = { fg = "#da70d6" }
        hl["@property.json"] = { fg = "#dddddd" }
      end,
    },
  },
}
