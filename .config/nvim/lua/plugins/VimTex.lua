return {
	"lervag/vimtex",
	ft = { "tex", "plaintex", "bib" },
	init = function()
		vim.g.vimtex_view_method = "zathura"
	end,
}
