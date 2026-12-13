local icons = require("helpers.icon-map")
local theme = require("theme")

local apps = { "Slack", "Microsoft Outlook" }

sbar.add("item", "notifications.spacer", {
	position = "right",
	padding_right = 10,
})

local items = {}
local last = {}

-- One shell for all apps; each app's output is terminated by "@@" so missing apps keep their slot.
local command = "for a in"
for _, app in ipairs(apps) do
	command = command .. " '" .. app .. "'"
end
command = command .. '; do lsappinfo -all info -only StatusLabel "$a"; echo @@; done'

local function updateNotifications()
	sbar.exec(command, function(output)
		local i = 0
		for chunk in tostring(output):gmatch("(.-)@@") do
			i = i + 1
			local item = items[i]
			if not item then
				break
			end
			local notification = chunk:match('"label"="(.-)"') or ""
			if notification ~= last[i] then
				last[i] = notification
				item:set({
					label = {
						string = notification,
					},
				})
			end
		end
	end)
end

for i, app in ipairs(apps) do
	local normalized_name, _ = app:lower():gsub(" ", "-")

	items[i] = sbar.add("item", "notifications." .. normalized_name, {
		position = "right",
		background = {
			padding_left = 5,
			padding_right = 5,
		},
		icon = {
			string = icons[app],
			font = {
				family = theme.fonts.app_icons,
				size = 14,
			},
		},
		label = {
			y_offset = 6,
			padding_left = 3,
			font = {
				size = 10,
			},
		},
		click_script = "osascript -e 'tell application \"" .. app .. "\" to activate'",
	})
end

-- A single item drives the polling for all apps.
items[1]:set({ update_freq = 10 })
items[1]:subscribe({ "forced", "routine", "system_woke" }, updateNotifications)
