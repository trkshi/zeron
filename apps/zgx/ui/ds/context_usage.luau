local locale = require("@self/locale")
local HoverCard = require("@self/hover_card")
local progress = require("@self/progress")

export type Usage = { tokens: number?, window: number? }

local M = {}

function M.grouped(n: number): string
	local digits = string.format("%d", math.max(0, math.floor(n + 0.5)))
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	return (string.gsub(out, "^,", ""))
end

-- A count of tokens, short: "950", "9.5k", "223k", "1.0M".
function M.short(n: number): string
	n = math.max(0, n)
	if n < 1000 then
		return string.format("%d", math.floor(n + 0.5))
	elseif n < 10000 then
		return (string.gsub(string.format("%.1f", n / 1000), "%.0$", "")) .. "k"
	elseif n < 999500 then
		return string.format("%d", math.floor(n / 1000 + 0.5)) .. "k"
	end
	return string.format("%.1f", n / 1000000) .. "M"
end

function M.fraction(u: Usage?): number?
	if u and u.tokens and u.window and u.window > 0 then
		return math.clamp(u.tokens / u.window, 0, 1)
	end
	return nil
end

function M.lines(u: Usage?): (string, string?)
	local tokens = if u then u.tokens else nil
	local window = if u then u.window else nil
	if tokens and window and window > 0 then
		return locale.s("ds.composer.context.of", { used = M.grouped(tokens), window = M.grouped(window) }),
			locale.s("ds.composer.context.left", { n = M.grouped(math.max(window - tokens, 0)) })
	elseif tokens then
		return locale.s("ds.composer.context.used_only", { n = M.grouped(tokens) }), locale.s("ds.composer.context.no_limit")
	elseif window and window > 0 then
		return locale.s("ds.composer.context.capacity", { n = M.grouped(window) }), locale.s("ds.composer.context.waiting")
	end
	return locale.s("ds.composer.context.unreported"), nil
end

function M.ink(f: number): string
	return if f >= 0.9 then "$danger" elseif f >= 0.75 then "$warning" else "$text.secondary"
end

function M.Ring(props: { fraction: () -> number, ink: ((f: number) -> string)? }): Node
	local ink = props.ink or M.ink
	return ui.canvas {
		w = 12,
		h = 12,
		shrink = 0,
		draw = function(c, w, h)
			local f = props.fraction()
			c:stroke(ui.path():arc(w / 2, h / 2, 5.25, 0, 360), "$border.strong", 1.5)
			if f > 0 then
				c:stroke(ui.path():arc(w / 2, h / 2, 5.25, -90, 360 * f), ink(f), 1.5, { cap = "round" })
			end
		end,
	}
end

local SEGMENTS = 20
local SEG_W = 2
local SEG_GAP = 1.5
local SEG_H = 10

function M.Bar(props: { fraction: () -> number, ink: ((f: number) -> string)? }): Node
	local ink = props.ink or M.ink
	return ui.canvas {
		w = SEGMENTS * SEG_W + (SEGMENTS - 1) * SEG_GAP,
		h = SEG_H,
		shrink = 0,
		draw = function(c, _w, h)
			local f = math.clamp(props.fraction(), 0, 1)
			local lit = if f > 0 then math.max(1, math.floor(f * SEGMENTS + 0.5)) else 0
			local on = ink(f)
			for i = 0, SEGMENTS - 1 do
				c:rect(i * (SEG_W + SEG_GAP), 0, SEG_W, h, if i < lit then on else "$border.strong", 0.5)
			end
		end,
	}
end

function M.Detail(props: { usage: () -> Usage? }): Node
	local usage = props.usage
	local function fraction(): number
		return M.fraction(usage()) or 0
	end
	return ui.row {
		items = "center",
		gap = "$space.2",
		shrink = 0,
		ui.text {
			locale.t("ds.composer.context.label"),
			shrink = 0,
			text_size = "$font.size.sm",
			color = "$text.tertiary",
		},
		M.Bar { fraction = fraction },
		ui.text {
			function(): string
				local u = usage()
				return locale.s("ds.composer.context.brief", {
					used = M.short(if u and u.tokens then u.tokens else 0),
					window = M.short(if u and u.window then u.window else 0),
					n = math.floor(fraction() * 100 + 0.5),
				})
			end,
			tabular = true,
			shrink = 0,
			text_size = "$font.size.sm",
			color = function(): string
				local f = fraction()
				return if f >= 0.75 then M.ink(f) else "$text.tertiary"
			end,
		},
	}
end

function M.usage_ink(f: number): string
	return if f >= 0.95 then "$danger" elseif f >= 0.8 then "$warning" else "$accent"
end

local function tone(f: number): progress.Tone
	return if f >= 0.9 then "danger" elseif f >= 0.75 then "warning" else "neutral"
end

function M.Card(props: { usage: () -> Usage? }): Node
	local usage = props.usage
	local function fraction(): number?
		return M.fraction(usage())
	end
	local function known(): boolean
		return fraction() ~= nil
	end
	return HoverCard.Card {
		id = "composer-context-card",
		w = 248,
		p = "$space.1",
		gap = 0,
		ui.row {
			h = "$zeron.menu.heading",
			px = "$space.2",
			gap = "$space.2",
			items = "center",
			ui.text {
				locale.t("ds.composer.context.heading"),
				grow = 1,
				text_size = "$font.size.xs",
				weight = "$font.weight.medium",
				color = "$text.tertiary",
			},
			ui.show(known, ui.text {
				function(): string
					return locale.s("ds.composer.context.percent", { n = math.floor((fraction() or 0) * 100 + 0.5) })
				end,
				tabular = true,
				text_size = "$font.size.xs",
				weight = "$font.weight.medium",
				color = function(): string
					return M.ink(fraction() or 0)
				end,
			}),
		},
		ui.column {
			px = "$space.2",
			pt = "$space.1",
			pb = "$space.2",
			gap = "$space.2",
			ui.show(known, progress.ProgressBar {
				value = fraction,
				size = "thin",
				w_full = true,
				label = locale.t("ds.composer.context.heading"),
				tone = function(): progress.Tone
					return tone(fraction() or 0)
				end,
			}),
			ui.column {
				gap = "$zeron.space.hair",
				ui.text {
					function(): string
						return (M.lines(usage()))
					end,
					id = "composer-context-used",
					tabular = true,
					text_size = "$font.size.sm",
					line_height = "$font.line.sm",
					weight = "$font.weight.medium",
					color = "$text.primary",
				},
				ui.show(function(): boolean
					local _, second = M.lines(usage())
					return second ~= nil
				end, ui.text {
					function(): string
						local _, second = M.lines(usage())
						return second or ""
					end,
					id = "composer-context-left",
					tabular = true,
					text_size = "$font.size.sm",
					line_height = "$font.line.sm",
					color = "$text.tertiary",
				}),
			},
		},
	}
end

return M
