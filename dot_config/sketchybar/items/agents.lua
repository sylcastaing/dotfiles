local icons = require("helpers.icon-map")
local theme = require("theme")

local script = os.getenv("HOME") .. "/.config/sketchybar/plugins/agent-status"
local sketchybar = "/opt/homebrew/bin/sketchybar"
local icon_dir = os.getenv("HOME") .. "/.config/sketchybar/icons"
local max_rows = 10
local glyph_font = { family = "Hack Nerd Font", style = "Regular", size = 10 }
-- Same text as the workspace numbers.
local count_font = { family = theme.fonts.text, style = "Semibold", size = 11 }
-- Same palette as the rest of the bar: white when there is something, gray otherwise.
local active_color = theme.colors.white
local dim = theme.colors.medium_gray
-- Pills drawn like the AeroSpace workspaces on the left.
local edge = 5
local pill = { color = theme.colors.gray, height = 20, corner_radius = 6 }

local states = {
	working = { glyph = "\u{f013}" },
	waiting = { glyph = "\u{f0f3}" },
	done = { glyph = "\u{f00c}" },
}
-- Right items are laid out right to left, from the notifications toward the notch.
local counter_order = { "done", "waiting", "working" }

local tools = {
	{
		key = "vibe",
		name = "Vibe",
		-- No Mistral glyph in the fonts: the logo Vibe ships (ai.mistral.vibe/icon.json) rendered to PNG.
		image = { active = icon_dir .. "/mistral.png", dim = icon_dir .. "/mistral-dim.png" },
	},
	{
		key = "claude",
		name = "Claude",
		icon = { string = icons["Claude"], color = active_color, font = { family = theme.fonts.app_icons, size = 11 } },
	},
}

sbar.add("event", "agents_changed")

local function spacer(name, width)
	sbar.add("item", name, { position = "right", width = width, icon = { drawing = false }, label = { drawing = false } })
end

local function ago(seconds)
	if seconds < 60 then
		return seconds .. "s"
	elseif seconds < 3600 then
		return math.floor(seconds / 60) .. " min"
	end
	return math.floor(seconds / 3600) .. " h"
end

local groups = {}

spacer("agents.spacer.right", 4)
for index, tool in ipairs(tools) do
	if index > 1 then
		spacer("agents.spacer." .. tool.key, 5)
	end
	local click = '"' .. script .. '" click ' .. tool.key
	local anchor_name = "agents." .. tool.key
	local names = { anchor_name }

	local counters = {}
	for _, state in ipairs(counter_order) do
		local name = anchor_name .. "." .. state
		counters[state] = sbar.add("item", name, {
			position = "right",
			padding_left = 0,
			padding_right = 4,
			-- Fixed slots: the three glyphs have different widths, the counters line up anyway.
			icon = { string = states[state].glyph, font = glyph_font, color = dim, width = 12, align = "center", padding_right = 2 },
			label = { string = "0", font = count_font, color = dim, width = 8, align = "left" },
			click_script = click,
		})
		table.insert(names, name)
	end
	counters[counter_order[1]]:set({ padding_right = edge })

	local anchor = sbar.add("item", anchor_name, {
		position = "right",
		padding_left = edge,
		padding_right = 6,
		icon = tool.icon or {
			string = "",
			width = 12,
			background = { drawing = true, image = { string = tool.image.active, scale = 0.27 } },
		},
		label = { drawing = false },
		click_script = click,
		popup = {
			align = "left",
			y_offset = 4,
			height = 22,
			background = { color = "0xf0000000", corner_radius = 10, border_width = 1, border_color = theme.colors.gray },
		},
	})

	sbar.add("bracket", anchor_name .. ".pill", names, { background = pill })

	local rows = {}
	for i = 1, max_rows do
		rows[i] = sbar.add("item", anchor_name .. ".row." .. i, {
			position = "popup." .. anchor_name,
			drawing = false,
			padding_left = 12,
			padding_right = 12,
			background = { height = 20 },
			icon = { font = { family = "Hack Nerd Font", style = "Regular", size = 12 }, padding_right = 6 },
			label = { font = { family = theme.fonts.text, style = "Medium", size = 12 } },
		})
	end

	-- Hovering opens the popup: a click at the top of the screen also brings down the auto-hidden
	-- macOS menu bar, which then covers this one. The popup sits below it and takes clicks fine.
	local function hover()
		for key, other in pairs(groups) do
			if key ~= tool.key then
				other.anchor:set({ popup = { drawing = false } })
			end
		end
		anchor:set({ popup = { drawing = true } })
	end
	anchor:subscribe("mouse.entered", hover)
	for _, counter in pairs(counters) do
		counter:subscribe("mouse.entered", hover)
		counter:subscribe("mouse.exited.global", function()
			anchor:set({ popup = { drawing = false } })
		end)
	end
	anchor:subscribe("mouse.exited.global", function()
		anchor:set({ popup = { drawing = false } })
	end)

	groups[tool.key] = { tool = tool, anchor = anchor, counters = counters, rows = rows }
end

local function render_counters(group, counts)
	for _, state in ipairs(counter_order) do
		local count = counts[state] or 0
		local color = count > 0 and active_color or dim
		local text = tostring(count)
		group.counters[state]:set({ icon = { color = color }, label = { string = text, color = color, width = 8 * #text } })
	end
	local active = counts.total > 0
	if group.tool.image then
		group.anchor:set({ icon = { background = { image = { string = active and group.tool.image.active or group.tool.image.dim } } } })
	else
		group.anchor:set({ icon = { color = active and active_color or dim } })
	end
end

local function render_rows(group, sessions)
	local i = 0
	for _, session in ipairs(sessions) do
		if session.tool == group.tool.key and i < max_rows then
			i = i + 1
			local state = states[session.state] or states.working
			local unseen = session.state ~= "done" or not session.seen
			group.rows[i]:set({
				drawing = true,
				icon = { string = state.glyph, color = unseen and active_color or dim, padding_right = 6 },
				label = {
					string = session.name .. "   " .. session.project .. " · " .. ago(session.ago),
					color = unseen and theme.colors.white or theme.colors.medium_gray,
				},
				-- Left click goes to the session, right click only marks it seen.
				click_script = '[ "$BUTTON" = right ] && "' .. script .. '" seen ' .. session.id
					.. ' || "' .. script .. '" jump ' .. session.id
					.. "; " .. sketchybar .. " --set agents." .. group.tool.key .. " popup.drawing=off",
			})
		end
	end
	if i == 0 then
		i = 1
		group.rows[1]:set({
			drawing = true,
			icon = { string = "", padding_right = 0 },
			label = { string = "No " .. group.tool.name .. " session", color = theme.colors.medium_gray },
			click_script = "",
		})
	end
	for j = i + 1, max_rows do
		group.rows[j]:set({ drawing = false })
	end
end

local function render(data)
	if type(data) ~= "table" or not data.claude then
		return
	end
	for key, group in pairs(groups) do
		render_counters(group, data[key])
		render_rows(group, data.sessions or {})
	end
end

local function update()
	sbar.exec('"' .. script .. '" scan', render)
end

local driver = groups.claude.anchor
driver:set({ update_freq = 30 })
driver:subscribe({ "forced", "routine", "system_woke", "agents_changed" }, update)
