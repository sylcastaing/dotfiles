local theme = require("theme")

sbar.exec("killall stats_provider >/dev/null; stats_provider --cpu usage --memory ram_usage --battery percentage state --interval 2")

local ram_label = sbar.add("item", "ram.label", {
	position = "right",
	padding_right = 10,
	width = 28,
	label = {
		font = {
			size = 10,
		},
	},
})

local ram = sbar.add("graph", "ram", 28, {
	position = "right",
	padding_right = 10,
	icon = {
		string = ":ram:",
		font = {
			size = 16,
		},
		padding_right = 5,
	},
	graph = {
		color = theme.colors.medium_gray,
		fill_color = theme.colors.gray,
		line_width = 1,
	},
	y_offset = -2,
	background = {
		height = 20,
		drawing = true,
	},
})

local cpu_label = sbar.add("item", "cpu.label", {
	position = "right",
	padding_right = 10,
	width = 28,
	label = {
		font = {
			size = 10,
		},
	},
})

local cpu = sbar.add("graph", "cpu", 28, {
	position = "right",
	padding_right = 10,
	icon = {
		string = ":cpu:",
		font = {
			size = 12,
		},
		padding_right = 5,
	},
	graph = {
		color = theme.colors.medium_gray,
		fill_color = theme.colors.gray,
		line_width = 1,
	},
	background = {
		height = 24,
		drawing = true,
	},
})

local last_ram, last_cpu

ram:subscribe({ "system_stats" }, function(env)
	ram:push({ env.RAM_USAGE:match("(%d+)") / 100 })
	cpu:push({ env.CPU_USAGE:match("(%d+)") / 100 })

	if env.RAM_USAGE ~= last_ram then
		last_ram = env.RAM_USAGE
		ram_label:set({ label = { string = env.RAM_USAGE } })
	end
	if env.CPU_USAGE ~= last_cpu then
		last_cpu = env.CPU_USAGE
		cpu_label:set({ label = { string = env.CPU_USAGE } })
	end
end)
