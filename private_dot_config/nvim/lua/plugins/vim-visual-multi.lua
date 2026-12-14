return {
  "mg979/vim-visual-multi",
  init = function()
    vim.g.VM_default_mappings = 1
    vim.g.VM_maps = {
      ["Find Under"] = "<C-n>",
      ["Select All"] = "<C-a>",
    }
  end,
}
