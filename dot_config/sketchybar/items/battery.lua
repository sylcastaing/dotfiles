local theme = require("theme")

local battery_percentage = sbar.add("item", "items.battery_percentage", {
	position = "right",
	padding_right = 5,
	padding_left = 5,
	label = {
		font = {
			size = 10,
		},
	},
})

local battery = sbar.add("item", "items.battery", {
	position = "right",
	padding_left = 5,
	icon = {
		font = {
			family = theme.fonts.icon,
			size = 16,
		},
	},
})

local last_icon, last_label

-- Fed by stats_provider (started in graphs.lua with --battery percentage state).
battery:subscribe({ "system_stats" }, function(env)
	local charge = tonumber((env.BATTERY_PERCENTAGE or ""):match("(%d+)"))
	if not charge then
		return
	end

	local charging = env.BATTERY_STATE ~= "discharging"
	local label = charge .. "%"
	local icon = charging and "󰂄"
		or charge >= 90 and "󰂂"
		or charge >= 80 and "󰂁"
		or charge >= 70 and "󰂀"
		or charge >= 60 and "󰁿"
		or charge >= 50 and "󰁾"
		or charge >= 40 and "󰁽"
		or charge >= 30 and "󰁼"
		or charge >= 20 and "󰁻"
		or "󰁺"

	if icon ~= last_icon then
		last_icon = icon
		battery:set({
			icon = {
				string = icon,
			},
		})
	end
	if label ~= last_label then
		last_label = label
		battery_percentage:set({
			label = {
				string = label,
			},
		})
	end
end)
