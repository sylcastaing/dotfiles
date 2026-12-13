local theme = require("theme")

local clock = sbar.add("item", "clock", {
	position = "right",
	background = {
		padding_left = 5,
		padding_right = -5,
	},
	icon = {
		padding_right = 5,
		font = {
			family = theme.fonts.text,
			style = "bold",
			size = 12,
		},
	},
	label = {
		font = {
			size = 12,
		},
	},
	update_freq = 10,
})

local last_time

clock:subscribe({ "forced", "routine", "system_woke" }, function()
	local time = os.date("%H:%M")
	if time == last_time then
		return
	end
	last_time = time

	clock:set({
		icon = {
			string = os.date("%a %b %d"),
		},
		label = {
			string = time,
		},
	})
end)
