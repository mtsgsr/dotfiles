-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

local map = vim.keymap.set

map("n", "<Tab>", "<leader>bb", { desc = "Cycle between current and previous buffers", remap = true })
map("n", "<C-Left>", "b", { desc = "Go left one word" })
map("n", "<C-Down>", "5j", { desc = "Go down 5 lines" })
map("n", "<C-Up>", "5k", { desc = "Go up 5 lines" })
map("n", "<C-Right>", "w", { desc = "Go right one word" })
map("n", "<A-Down>", "<cmd>m .+1<cr>==", { desc = "Move Down" })
map("n", "<A-Up>", "<cmd>m .-2<cr>==", { desc = "Move Up" })
map("i", "<A-Down>", "<esc><cmd>m .+1<cr>==gi", { desc = "Move Down" })
map("i", "<A-Up>", "<esc><cmd>m .-2<cr>==gi", { desc = "Move Up" })
map("v", "<A-Down>", ":m '>+1<cr>gv=gv", { desc = "Move Down" })
map("v", "<A-Up>", ":m '<-2<cr>gv=gv", { desc = "Move Up" })
map("n", "<S-Left>", "<cmd>wincmd h<cr>", { desc = "Go to Left Window" })
map("n", "<S-Down>", "<cmd>wincmd j<cr>", { desc = "Go to Lower Window" })
map("n", "<S-Up>", "<cmd>wincmd k<cr>", { desc = "Go to Upper Window" })
map("n", "<S-Right>", "<cmd>wincmd l<cr>", { desc = "Go to Right Window" })
map("n", "<C-k>", "<cmd>resize +2<cr>", { desc = "Increase Window Height" })
map("n", "<C-j>", "<cmd>resize -2<cr>", { desc = "Decrease Window Height" })
map("n", "<C-l>", "<cmd>vertical resize +2<cr>", { desc = "Increase Window Width" })
map("n", "<C-h>", "<cmd>vertical resize -2<cr>", { desc = "Decrease Window Width" })
map({ "n", "v" }, "<C-e>", "$", { desc = "Go to End of Line" })
map({ "n", "v" }, "<C-q>", "^", { desc = "Go to Start of Line" })
