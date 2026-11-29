--[[
	CursiveDraw — 60 FPS Anti-Aliased Apple iPadOS Cursive Calligraphy Engine
	3-Tier Renderer (100% smooth GPU-filtered anti-aliased calligraphy for ANY player name):
	  Tier 1: Roblox EditableImage (512x112 2x Retina live buffer WritePixelsBuffer at 60 FPS)
	  Tier 2: Pure Luau Anti-Aliased SDF 24-Frame PNG Spritesheet Encoder (1020x624 RGBA8,
	          3x8 cells = 338x76 inner rect, cached via writefile + getcustomasset + Porter-Duff 60 FPS cross-fade)
	  Tier 3: Lightweight vector segment fallback when neither EditableImage nor getcustomasset exists
]]

local CursiveDraw = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local AssetService = cloneref(game:GetService("AssetService"))

local Creator = require("./Creator")
local New = Creator.New

-- =========================================================================
-- 1. LUSH APPLE iPadOS CUBIC-BEZIER CURSIVE GLYPH TABLE
--    Grid: Y=14 (cap/ascender), Y=46 (x-height), Y=74 (baseline), Y=96 (descender)
--    Designed for bold, silky fountain-pen ink with generous open curves & zero kinks
-- =========================================================================
local GLYPHS = {
	-- Lowercase cursive (a-z)
	a = {
		w = 36,
		joinOut = { 36, 66 },
		strokes = {
			{
				{ { 26, 49 }, { 20, 42 }, { 8, 45 }, { 5, 60 } },
				{ { 5, 60 }, { 3, 72 }, { 12, 76 }, { 21, 68 } },
				{ { 21, 68 }, { 26, 62 }, { 29, 53 }, { 30, 46 } },
				{ { 30, 46 }, { 27, 56 }, { 26, 68 }, { 28, 73 } },
				{ { 28, 73 }, { 30, 76 }, { 34, 73 }, { 36, 66 } },
			},
		},
	},
	b = {
		w = 35,
		joinIn = { 0, 66 },
		joinOut = { 35, 56 },
		strokes = {
			{
				{ { 0, 66 }, { 11, 52 }, { 24, 28 }, { 25, 16 } },
				{ { 25, 16 }, { 25, 10 }, { 16, 11 }, { 13, 23 } },
				{ { 13, 23 }, { 8, 40 }, { 5, 60 }, { 9, 72 } },
				{ { 9, 72 }, { 14, 77 }, { 28, 71 }, { 29, 58 } },
				{ { 29, 58 }, { 30, 49 }, { 22, 47 }, { 21, 54 } },
				{ { 21, 54 }, { 21, 60 }, { 28, 61 }, { 35, 56 } },
			},
		},
	},
	c = {
		w = 31,
		joinOut = { 31, 66 },
		strokes = {
			{
				{ { 27, 50 }, { 23, 42 }, { 10, 44 }, { 5, 58 } },
				{ { 5, 58 }, { 2, 70 }, { 10, 76 }, { 21, 73 } },
				{ { 21, 73 }, { 26, 72 }, { 29, 69 }, { 31, 66 } },
			},
		},
	},
	d = {
		w = 38,
		joinOut = { 38, 66 },
		strokes = {
			{
				{ { 25, 49 }, { 19, 42 }, { 7, 45 }, { 4, 60 } },
				{ { 4, 60 }, { 2, 72 }, { 12, 76 }, { 21, 68 } },
				{ { 21, 68 }, { 28, 58 }, { 34, 30 }, { 36, 15 } },
				{ { 36, 15 }, { 33, 30 }, { 27, 56 }, { 28, 71 } },
				{ { 28, 71 }, { 29, 76 }, { 35, 73 }, { 38, 66 } },
			},
		},
	},
	e = {
		w = 32,
		joinIn = { 0, 67 },
		joinOut = { 32, 66 },
		strokes = {
			{
				{ { 0, 67 }, { 12, 61 }, { 25, 54 }, { 24, 47 } },
				{ { 24, 47 }, { 23, 42 }, { 13, 43 }, { 8, 51 } },
				{ { 8, 51 }, { 3, 60 }, { 7, 74 }, { 18, 74 } },
				{ { 18, 74 }, { 25, 74 }, { 29, 70 }, { 32, 66 } },
			},
		},
	},
	f = {
		w = 30,
		joinIn = { 0, 66 },
		joinOut = { 30, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 11, 52 }, { 23, 27 }, { 25, 16 } },
				{ { 25, 16 }, { 26, 10 }, { 18, 11 }, { 15, 22 } },
				{ { 15, 22 }, { 10, 44 }, { 5, 72 }, { 2, 90 } },
				{ { 2, 90 }, { 1, 96 }, { 8, 96 }, { 11, 88 } },
				{ { 11, 88 }, { 14, 80 }, { 16, 70 }, { 22, 67 } },
				{ { 22, 67 }, { 25, 66 }, { 28, 66 }, { 30, 66 } },
			},
		},
		marks = {
			{
				{ { 8, 48 }, { 15, 47 }, { 22, 46 }, { 28, 45 } },
			},
		},
	},
	g = {
		w = 36,
		joinOut = { 36, 66 },
		strokes = {
			{
				{ { 26, 49 }, { 21, 42 }, { 8, 45 }, { 5, 59 } },
				{ { 5, 59 }, { 3, 71 }, { 12, 75 }, { 21, 68 } },
				{ { 21, 68 }, { 26, 62 }, { 29, 52 }, { 30, 46 } },
				{ { 30, 46 }, { 26, 62 }, { 21, 82 }, { 15, 92 } },
				{ { 15, 92 }, { 11, 97 }, { 3, 95 }, { 5, 88 } },
				{ { 5, 88 }, { 8, 80 }, { 22, 74 }, { 36, 66 } },
			},
		},
	},
	h = {
		w = 39,
		joinIn = { 0, 68 },
		joinOut = { 39, 66 },
		strokes = {
			{
				{ { 0, 68 }, { 12, 56 }, { 25, 32 }, { 26, 16 } },
				{ { 26, 16 }, { 27, 10 }, { 18, 11 }, { 14, 22 } },
				{ { 14, 22 }, { 9, 38 }, { 5, 58 }, { 4, 74 } },
				{ { 4, 74 }, { 10, 58 }, { 19, 45 }, { 27, 46 } },
				{ { 27, 46 }, { 33, 47 }, { 30, 60 }, { 28, 70 } },
				{ { 28, 70 }, { 28, 76 }, { 34, 74 }, { 39, 66 } },
			},
		},
	},
	i = {
		w = 21,
		joinIn = { 0, 66 },
		joinOut = { 21, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 7, 60 }, { 12, 52 }, { 14, 46 } },
				{ { 14, 46 }, { 12, 56 }, { 9, 66 }, { 10, 72 } },
				{ { 10, 72 }, { 12, 76 }, { 17, 73 }, { 21, 66 } },
			},
		},
		marks = {
			{
				{ { 15, 33 }, { 16, 33 }, { 17, 34 }, { 16, 35 } },
			},
		},
	},
	j = {
		w = 24,
		joinIn = { 2, 66 },
		joinOut = { 24, 66 },
		strokes = {
			{
				{ { 2, 66 }, { 9, 60 }, { 15, 52 }, { 17, 46 } },
				{ { 17, 46 }, { 14, 62 }, { 10, 82 }, { 6, 92 } },
				{ { 6, 92 }, { 3, 97 }, { -3, 94 }, { 0, 87 } },
				{ { 0, 87 }, { 4, 80 }, { 14, 74 }, { 24, 66 } },
			},
		},
		marks = {
			{
				{ { 18, 33 }, { 19, 33 }, { 20, 34 }, { 19, 35 } },
			},
		},
	},
	k = {
		w = 37,
		joinIn = { 0, 68 },
		joinOut = { 37, 66 },
		strokes = {
			{
				{ { 0, 68 }, { 11, 54 }, { 24, 28 }, { 25, 16 } },
				{ { 25, 16 }, { 26, 10 }, { 17, 11 }, { 13, 22 } },
				{ { 13, 22 }, { 8, 38 }, { 5, 58 }, { 4, 74 } },
				{ { 4, 74 }, { 10, 58 }, { 20, 44 }, { 28, 46 } },
				{ { 28, 46 }, { 33, 48 }, { 26, 58 }, { 15, 61 } },
				{ { 15, 61 }, { 21, 65 }, { 26, 74 }, { 30, 74 } },
				{ { 30, 74 }, { 33, 74 }, { 35, 70 }, { 37, 66 } },
			},
		},
	},
	l = {
		w = 27,
		joinIn = { 0, 66 },
		joinOut = { 27, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 10, 50 }, { 22, 26 }, { 23, 15 } },
				{ { 23, 15 }, { 24, 9 }, { 15, 11 }, { 11, 23 } },
				{ { 11, 23 }, { 6, 40 }, { 3, 60 }, { 8, 72 } },
				{ { 8, 72 }, { 11, 77 }, { 20, 74 }, { 27, 66 } },
			},
		},
	},
	m = {
		w = 54,
		joinIn = { 0, 66 },
		joinOut = { 54, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 5, 55 }, { 9, 46 }, { 13, 46 } },
				{ { 13, 46 }, { 16, 47 }, { 11, 62 }, { 9, 73 } },
				{ { 9, 73 }, { 14, 57 }, { 22, 45 }, { 29, 46 } },
				{ { 29, 46 }, { 33, 47 }, { 28, 62 }, { 26, 73 } },
				{ { 26, 73 }, { 31, 57 }, { 39, 45 }, { 45, 46 } },
				{ { 45, 46 }, { 49, 48 }, { 45, 63 }, { 45, 71 } },
				{ { 45, 71 }, { 45, 76 }, { 50, 74 }, { 54, 66 } },
			},
		},
	},
	n = {
		w = 38,
		joinIn = { 0, 66 },
		joinOut = { 38, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 5, 55 }, { 10, 46 }, { 14, 46 } },
				{ { 14, 46 }, { 17, 47 }, { 12, 62 }, { 10, 73 } },
				{ { 10, 73 }, { 15, 57 }, { 23, 45 }, { 30, 46 } },
				{ { 30, 46 }, { 34, 48 }, { 30, 63 }, { 29, 71 } },
				{ { 29, 71 }, { 29, 76 }, { 34, 74 }, { 38, 66 } },
			},
		},
	},
	o = {
		w = 34,
		joinIn = { 2, 64 },
		joinOut = { 34, 55 },
		strokes = {
			{
				{ { 2, 64 }, { 9, 52 }, { 19, 44 }, { 26, 46 } },
				{ { 26, 46 }, { 33, 49 }, { 29, 68 }, { 17, 74 } },
				{ { 17, 74 }, { 7, 78 }, { 1, 66 }, { 5, 55 } },
				{ { 5, 55 }, { 9, 46 }, { 21, 44 }, { 26, 51 } },
				{ { 26, 51 }, { 28, 56 }, { 31, 57 }, { 34, 55 } },
			},
		},
	},
	p = {
		w = 36,
		joinIn = { 0, 66 },
		joinOut = { 36, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 6, 58 }, { 11, 50 }, { 14, 46 } },
				{ { 14, 46 }, { 11, 62 }, { 7, 80 }, { 3, 95 } },
				{ { 3, 95 }, { 7, 78 }, { 12, 56 }, { 18, 48 } },
				{ { 18, 48 }, { 26, 44 }, { 32, 50 }, { 30, 62 } },
				{ { 30, 62 }, { 28, 72 }, { 17, 76 }, { 12, 71 } },
				{ { 12, 71 }, { 18, 75 }, { 30, 73 }, { 36, 66 } },
			},
		},
	},
	q = {
		w = 36,
		joinOut = { 36, 66 },
		strokes = {
			{
				{ { 26, 49 }, { 21, 42 }, { 8, 45 }, { 5, 59 } },
				{ { 5, 59 }, { 3, 71 }, { 12, 75 }, { 21, 68 } },
				{ { 21, 68 }, { 26, 62 }, { 29, 52 }, { 30, 46 } },
				{ { 30, 46 }, { 26, 62 }, { 22, 80 }, { 19, 94 } },
				{ { 19, 94 }, { 22, 88 }, { 30, 76 }, { 36, 66 } },
			},
		},
	},
	r = {
		w = 29,
		joinIn = { 0, 66 },
		joinOut = { 29, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 6, 58 }, { 12, 50 }, { 14, 45 } },
				{ { 14, 45 }, { 17, 48 }, { 22, 49 }, { 25, 48 } },
				{ { 25, 48 }, { 21, 56 }, { 18, 66 }, { 19, 72 } },
				{ { 19, 72 }, { 21, 76 }, { 26, 73 }, { 29, 66 } },
			},
		},
	},
	s = {
		w = 30,
		joinIn = { 0, 66 },
		joinOut = { 30, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 8, 59 }, { 16, 51 }, { 19, 45 } },
				{ { 19, 45 }, { 24, 51 }, { 26, 61 }, { 21, 70 } },
				{ { 21, 70 }, { 17, 76 }, { 7, 76 }, { 6, 71 } },
				{ { 6, 71 }, { 13, 74 }, { 24, 72 }, { 30, 66 } },
			},
		},
	},
	t = {
		w = 26,
		joinIn = { 0, 66 },
		joinOut = { 26, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 9, 54 }, { 17, 34 }, { 20, 20 } },
				{ { 20, 20 }, { 16, 37 }, { 11, 58 }, { 12, 71 } },
				{ { 12, 71 }, { 14, 76 }, { 21, 74 }, { 26, 66 } },
			},
		},
		marks = {
			{
				{ { 7, 40 }, { 15, 39 }, { 22, 38 }, { 28, 37 } },
			},
		},
	},
	u = {
		w = 36,
		joinIn = { 0, 66 },
		joinOut = { 36, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 5, 58 }, { 10, 50 }, { 12, 46 } },
				{ { 12, 46 }, { 9, 58 }, { 7, 71 }, { 14, 74 } },
				{ { 14, 74 }, { 20, 75 }, { 26, 63 }, { 29, 46 } },
				{ { 29, 46 }, { 27, 57 }, { 25, 68 }, { 27, 73 } },
				{ { 27, 73 }, { 29, 76 }, { 33, 73 }, { 36, 66 } },
			},
		},
	},
	v = {
		w = 33,
		joinIn = { 0, 66 },
		joinOut = { 33, 56 },
		strokes = {
			{
				{ { 0, 66 }, { 5, 56 }, { 10, 47 }, { 13, 47 } },
				{ { 13, 47 }, { 11, 58 }, { 12, 72 }, { 18, 74 } },
				{ { 18, 74 }, { 24, 74 }, { 29, 58 }, { 31, 48 } },
				{ { 31, 48 }, { 28, 54 }, { 30, 58 }, { 33, 56 } },
			},
		},
	},
	w = {
		w = 48,
		joinIn = { 0, 66 },
		joinOut = { 48, 56 },
		strokes = {
			{
				{ { 0, 66 }, { 5, 56 }, { 9, 47 }, { 12, 47 } },
				{ { 12, 47 }, { 9, 59 }, { 9, 72 }, { 16, 74 } },
				{ { 16, 74 }, { 22, 74 }, { 26, 61 }, { 28, 48 } },
				{ { 28, 48 }, { 26, 60 }, { 26, 72 }, { 33, 74 } },
				{ { 33, 74 }, { 39, 74 }, { 44, 58 }, { 46, 48 } },
				{ { 46, 48 }, { 43, 54 }, { 45, 58 }, { 48, 56 } },
			},
		},
	},
	x = {
		w = 32,
		joinIn = { 0, 66 },
		joinOut = { 32, 66 },
		strokes = {
			{
				{ { 3, 52 }, { 8, 46 }, { 13, 48 }, { 16, 58 } },
				{ { 16, 58 }, { 19, 68 }, { 24, 75 }, { 32, 66 } },
			},
		},
		marks = {
			{
				{ { 28, 47 }, { 20, 56 }, { 12, 66 }, { 4, 74 } },
			},
		},
	},
	y = {
		w = 37,
		joinIn = { 0, 66 },
		joinOut = { 37, 66 },
		strokes = {
			{
				{ { 0, 66 }, { 5, 57 }, { 10, 49 }, { 12, 46 } },
				{ { 12, 46 }, { 9, 59 }, { 8, 71 }, { 15, 74 } },
				{ { 15, 74 }, { 21, 74 }, { 27, 62 }, { 30, 46 } },
				{ { 30, 46 }, { 26, 64 }, { 21, 83 }, { 15, 92 } },
				{ { 15, 92 }, { 11, 97 }, { 3, 95 }, { 5, 88 } },
				{ { 5, 88 }, { 8, 80 }, { 22, 74 }, { 37, 66 } },
			},
		},
	},
	z = {
		w = 33,
		joinIn = { 0, 66 },
		joinOut = { 33, 66 },
		strokes = {
			{
				{ { 2, 53 }, { 8, 46 }, { 19, 46 }, { 25, 48 } },
				{ { 25, 48 }, { 19, 56 }, { 11, 66 }, { 6, 73 } },
				{ { 6, 73 }, { 13, 70 }, { 22, 74 }, { 19, 86 } },
				{ { 19, 86 }, { 16, 95 }, { 6, 96 }, { 8, 88 } },
				{ { 8, 88 }, { 11, 81 }, { 22, 73 }, { 33, 66 } },
			},
		},
	},

	-- Uppercase calligraphic capitals (A-Z)
	A = {
		w = 48,
		joinOut = { 48, 66 },
		strokes = {
			{
				{ { 3, 72 }, { 13, 54 }, { 24, 28 }, { 32, 14 } },
				{ { 32, 14 }, { 32, 32 }, { 32, 56 }, { 35, 71 } },
				{ { 35, 71 }, { 38, 76 }, { 44, 73 }, { 48, 66 } },
			},
		},
		marks = {
			{
				{ { 11, 54 }, { 21, 52 }, { 31, 51 }, { 41, 50 } },
			},
		},
	},
	B = {
		w = 45,
		strokes = {
			{
				{ { 19, 16 }, { 15, 36 }, { 10, 56 }, { 7, 74 } },
			},
			{
				{ { 11, 22 }, { 20, 12 }, { 39, 12 }, { 39, 25 } },
				{ { 39, 25 }, { 39, 36 }, { 26, 42 }, { 17, 43 } },
				{ { 17, 43 }, { 33, 43 }, { 41, 52 }, { 37, 65 } },
				{ { 37, 65 }, { 33, 76 }, { 16, 76 }, { 6, 72 } },
			},
		},
	},
	C = {
		w = 42,
		joinOut = { 42, 66 },
		strokes = {
			{
				{ { 38, 25 }, { 38, 14 }, { 25, 12 }, { 15, 22 } },
				{ { 15, 22 }, { 5, 35 }, { 2, 58 }, { 11, 70 } },
				{ { 11, 70 }, { 20, 78 }, { 34, 74 }, { 42, 66 } },
			},
		},
	},
	D = {
		w = 46,
		strokes = {
			{
				{ { 21, 16 }, { 16, 36 }, { 11, 56 }, { 7, 72 } },
				{ { 7, 72 }, { 17, 76 }, { 36, 72 }, { 41, 50 } },
				{ { 41, 50 }, { 45, 28 }, { 35, 14 }, { 18, 15 } },
				{ { 18, 15 }, { 10, 16 }, { 6, 21 }, { 9, 26 } },
			},
		},
	},
	E = {
		w = 40,
		joinOut = { 40, 66 },
		strokes = {
			{
				{ { 36, 21 }, { 34, 12 }, { 19, 13 }, { 13, 25 } },
				{ { 13, 25 }, { 9, 34 }, { 16, 42 }, { 25, 42 } },
				{ { 25, 42 }, { 11, 44 }, { 3, 56 }, { 7, 68 } },
				{ { 7, 68 }, { 12, 77 }, { 30, 75 }, { 40, 66 } },
			},
		},
	},
	F = {
		w = 40,
		strokes = {
			{
				{ { 8, 22 }, { 16, 14 }, { 29, 14 }, { 39, 15 } },
			},
			{
				{ { 23, 16 }, { 18, 36 }, { 12, 58 }, { 7, 74 } },
			},
			{
				{ { 11, 45 }, { 18, 44 }, { 25, 43 }, { 32, 43 } },
			},
		},
	},
	G = {
		w = 45,
		joinOut = { 45, 66 },
		strokes = {
			{
				{ { 37, 24 }, { 37, 13 }, { 23, 12 }, { 13, 24 } },
				{ { 13, 24 }, { 4, 38 }, { 3, 62 }, { 13, 72 } },
				{ { 13, 72 }, { 24, 78 }, { 37, 68 }, { 39, 52 } },
				{ { 39, 52 }, { 35, 52 }, { 29, 52 }, { 24, 52 } },
			},
		},
	},
	H = {
		w = 48,
		joinOut = { 48, 66 },
		strokes = {
			{
				{ { 16, 16 }, { 12, 36 }, { 8, 56 }, { 5, 74 } },
			},
			{
				{ { 40, 16 }, { 36, 36 }, { 32, 56 }, { 31, 71 } },
				{ { 31, 71 }, { 33, 76 }, { 41, 74 }, { 48, 66 } },
			},
		},
		marks = {
			{
				{ { 9, 46 }, { 19, 45 }, { 29, 44 }, { 38, 43 } },
			},
		},
	},
	I = {
		w = 30,
		strokes = {
			{
				{ { 8, 18 }, { 14, 14 }, { 22, 14 }, { 27, 17 } },
				{ { 27, 17 }, { 22, 34 }, { 15, 58 }, { 9, 72 } },
				{ { 9, 72 }, { 6, 76 }, { 16, 75 }, { 26, 71 } },
			},
		},
	},
	J = {
		w = 35,
		strokes = {
			{
				{ { 13, 18 }, { 19, 14 }, { 27, 14 }, { 32, 17 } },
				{ { 32, 17 }, { 27, 38 }, { 21, 66 }, { 15, 84 } },
				{ { 15, 84 }, { 10, 95 }, { 1, 93 }, { 3, 83 } },
				{ { 3, 83 }, { 6, 75 }, { 19, 70 }, { 32, 66 } },
			},
		},
	},
	K = {
		w = 46,
		joinOut = { 46, 66 },
		strokes = {
			{
				{ { 17, 16 }, { 13, 36 }, { 9, 56 }, { 5, 74 } },
			},
			{
				{ { 40, 17 }, { 31, 28 }, { 20, 39 }, { 12, 46 } },
				{ { 12, 46 }, { 21, 52 }, { 27, 66 }, { 33, 73 } },
				{ { 33, 73 }, { 37, 76 }, { 43, 73 }, { 46, 66 } },
			},
		},
	},
	L = {
		w = 39,
		joinOut = { 39, 66 },
		strokes = {
			{
				{ { 16, 26 }, { 24, 18 }, { 29, 12 }, { 25, 16 } },
				{ { 25, 16 }, { 19, 32 }, { 12, 54 }, { 6, 71 } },
				{ { 6, 71 }, { 4, 76 }, { 15, 73 }, { 25, 73 } },
				{ { 25, 73 }, { 31, 73 }, { 36, 70 }, { 39, 66 } },
			},
		},
	},
	M = {
		w = 60,
		joinOut = { 60, 66 },
		strokes = {
			{
				{ { 4, 74 }, { 10, 50 }, { 16, 26 }, { 22, 16 } },
				{ { 22, 16 }, { 23, 34 }, { 24, 52 }, { 27, 64 } },
				{ { 27, 64 }, { 34, 46 }, { 42, 26 }, { 48, 16 } },
				{ { 48, 16 }, { 47, 36 }, { 46, 58 }, { 49, 71 } },
				{ { 49, 71 }, { 51, 76 }, { 56, 73 }, { 60, 66 } },
			},
		},
	},
	N = {
		w = 48,
		strokes = {
			{
				{ { 5, 74 }, { 10, 50 }, { 16, 26 }, { 21, 16 } },
				{ { 21, 16 }, { 25, 34 }, { 29, 56 }, { 33, 72 } },
				{ { 33, 72 }, { 37, 52 }, { 41, 30 }, { 46, 16 } },
			},
		},
	},
	O = {
		w = 45,
		strokes = {
			{
				{ { 29, 15 }, { 16, 14 }, { 4, 32 }, { 5, 54 } },
				{ { 5, 54 }, { 6, 72 }, { 21, 78 }, { 33, 66 } },
				{ { 33, 66 }, { 44, 52 }, { 43, 22 }, { 29, 15 } },
			},
		},
	},
	P = {
		w = 42,
		strokes = {
			{
				{ { 18, 16 }, { 14, 36 }, { 10, 56 }, { 6, 74 } },
			},
			{
				{ { 11, 22 }, { 20, 12 }, { 39, 14 }, { 38, 29 } },
				{ { 38, 29 }, { 37, 44 }, { 22, 48 }, { 14, 46 } },
			},
		},
	},
	Q = {
		w = 46,
		strokes = {
			{
				{ { 28, 15 }, { 15, 14 }, { 4, 32 }, { 5, 54 } },
				{ { 5, 54 }, { 6, 72 }, { 20, 78 }, { 32, 66 } },
				{ { 32, 66 }, { 43, 52 }, { 42, 22 }, { 28, 15 } },
			},
		},
		marks = {
			{
				{ { 24, 62 }, { 31, 68 }, { 38, 74 }, { 45, 74 } },
			},
		},
	},
	R = {
		w = 45,
		joinOut = { 45, 66 },
		strokes = {
			{
				{ { 17, 16 }, { 13, 36 }, { 9, 56 }, { 5, 74 } },
			},
			{
				{ { 11, 22 }, { 20, 12 }, { 38, 14 }, { 37, 28 } },
				{ { 37, 28 }, { 36, 42 }, { 22, 46 }, { 14, 45 } },
				{ { 14, 45 }, { 23, 51 }, { 29, 65 }, { 34, 72 } },
				{ { 34, 72 }, { 37, 76 }, { 42, 73 }, { 45, 66 } },
			},
		},
	},
	S = {
		w = 40,
		strokes = {
			{
				{ { 35, 24 }, { 36, 14 }, { 23, 12 }, { 15, 20 } },
				{ { 15, 20 }, { 9, 28 }, { 15, 38 }, { 24, 44 } },
				{ { 24, 44 }, { 34, 51 }, { 36, 64 }, { 25, 72 } },
				{ { 25, 72 }, { 16, 77 }, { 5, 74 }, { 5, 66 } },
			},
		},
	},
	T = {
		w = 42,
		strokes = {
			{
				{ { 6, 19 }, { 17, 14 }, { 30, 14 }, { 40, 16 } },
			},
			{
				{ { 24, 16 }, { 19, 36 }, { 13, 56 }, { 8, 74 } },
			},
		},
	},
	U = {
		w = 46,
		joinOut = { 46, 66 },
		strokes = {
			{
				{ { 15, 18 }, { 11, 38 }, { 6, 62 }, { 14, 72 } },
				{ { 14, 72 }, { 22, 78 }, { 33, 62 }, { 39, 17 } },
				{ { 39, 17 }, { 36, 38 }, { 33, 58 }, { 35, 71 } },
				{ { 35, 71 }, { 37, 76 }, { 42, 73 }, { 46, 66 } },
			},
		},
	},
	V = {
		w = 45,
		strokes = {
			{
				{ { 11, 18 }, { 13, 38 }, { 16, 58 }, { 20, 73 } },
				{ { 20, 73 }, { 28, 56 }, { 36, 34 }, { 44, 16 } },
			},
		},
	},
	-- Signature Lush Apple Calligraphic 'W'
	W = {
		w = 60,
		strokes = {
			{
				{ { 3, 28 }, { 7, 16 }, { 16, 15 }, { 16, 26 } },
				{ { 16, 26 }, { 15, 44 }, { 14, 64 }, { 20, 73 } },
				{ { 20, 73 }, { 25, 76 }, { 32, 52 }, { 37, 29 } },
				{ { 37, 29 }, { 37, 46 }, { 37, 64 }, { 42, 73 } },
				{ { 42, 73 }, { 48, 76 }, { 55, 48 }, { 61, 16 } },
			},
		},
	},
	X = {
		w = 43,
		strokes = {
			{
				{ { 10, 18 }, { 18, 36 }, { 27, 56 }, { 36, 73 } },
			},
			{
				{ { 39, 17 }, { 28, 36 }, { 16, 56 }, { 6, 74 } },
			},
		},
	},
	Y = {
		w = 43,
		strokes = {
			{
				{ { 11, 18 }, { 13, 34 }, { 17, 46 }, { 23, 48 } },
				{ { 23, 48 }, { 30, 46 }, { 36, 32 }, { 41, 16 } },
				{ { 41, 16 }, { 34, 40 }, { 24, 68 }, { 15, 92 } },
				{ { 15, 92 }, { 11, 97 }, { 4, 95 }, { 7, 88 } },
			},
		},
	},
	Z = {
		w = 42,
		strokes = {
			{
				{ { 10, 20 }, { 19, 15 }, { 31, 15 }, { 38, 17 } },
				{ { 38, 17 }, { 28, 36 }, { 16, 56 }, { 5, 73 } },
				{ { 5, 73 }, { 16, 72 }, { 27, 72 }, { 38, 72 } },
			},
		},
	},

	-- Digits & Symbols
	["0"] = {
		w = 35,
		strokes = {
			{
				{ { 22, 22 }, { 12, 22 }, { 5, 38 }, { 6, 56 } },
				{ { 6, 56 }, { 7, 72 }, { 19, 76 }, { 27, 64 } },
				{ { 27, 64 }, { 34, 50 }, { 32, 24 }, { 22, 22 } },
			},
		},
	},
	["1"] = {
		w = 25,
		strokes = {
			{
				{ { 8, 32 }, { 13, 27 }, { 17, 23 }, { 20, 20 } },
				{ { 20, 20 }, { 17, 38 }, { 13, 56 }, { 10, 74 } },
			},
		},
	},
	["2"] = {
		w = 35,
		strokes = {
			{
				{ { 9, 32 }, { 12, 21 }, { 27, 19 }, { 29, 30 } },
				{ { 29, 30 }, { 30, 43 }, { 16, 58 }, { 5, 73 } },
				{ { 5, 73 }, { 15, 73 }, { 25, 73 }, { 32, 72 } },
			},
		},
	},
	["3"] = {
		w = 34,
		strokes = {
			{
				{ { 9, 28 }, { 14, 19 }, { 29, 20 }, { 29, 31 } },
				{ { 29, 31 }, { 28, 40 }, { 20, 45 }, { 14, 46 } },
				{ { 14, 46 }, { 26, 47 }, { 31, 58 }, { 25, 68 } },
				{ { 25, 68 }, { 20, 76 }, { 8, 75 }, { 5, 69 } },
			},
		},
	},
	["4"] = {
		w = 35,
		strokes = {
			{
				{ { 25, 21 }, { 18, 34 }, { 10, 46 }, { 4, 56 } },
				{ { 4, 56 }, { 14, 56 }, { 25, 56 }, { 32, 56 } },
			},
			{
				{ { 26, 22 }, { 23, 39 }, { 20, 57 }, { 18, 74 } },
			},
		},
	},
	["5"] = {
		w = 34,
		strokes = {
			{
				{ { 31, 22 }, { 23, 22 }, { 16, 22 }, { 12, 22 } },
				{ { 12, 22 }, { 10, 31 }, { 9, 39 }, { 8, 46 } },
				{ { 8, 46 }, { 19, 42 }, { 30, 48 }, { 28, 62 } },
				{ { 28, 62 }, { 26, 74 }, { 12, 77 }, { 5, 70 } },
			},
		},
	},
	["6"] = {
		w = 34,
		strokes = {
			{
				{ { 29, 24 }, { 22, 18 }, { 11, 26 }, { 7, 46 } },
				{ { 7, 46 }, { 4, 62 }, { 10, 75 }, { 21, 74 } },
				{ { 21, 74 }, { 30, 72 }, { 31, 56 }, { 23, 51 } },
				{ { 23, 51 }, { 14, 47 }, { 7, 54 }, { 7, 63 } },
			},
		},
	},
	["7"] = {
		w = 33,
		strokes = {
			{
				{ { 7, 23 }, { 16, 22 }, { 25, 22 }, { 31, 22 } },
				{ { 31, 22 }, { 24, 39 }, { 17, 57 }, { 11, 74 } },
			},
		},
	},
	["8"] = {
		w = 35,
		strokes = {
			{
				{ { 23, 21 }, { 12, 21 }, { 9, 34 }, { 17, 44 } },
				{ { 17, 44 }, { 28, 53 }, { 30, 68 }, { 19, 74 } },
				{ { 19, 74 }, { 7, 76 }, { 3, 62 }, { 13, 51 } },
				{ { 13, 51 }, { 23, 42 }, { 32, 32 }, { 23, 21 } },
			},
		},
	},
	["9"] = {
		w = 34,
		strokes = {
			{
				{ { 28, 36 }, { 29, 23 }, { 14, 19 }, { 9, 32 } },
				{ { 9, 32 }, { 6, 44 }, { 17, 51 }, { 26, 42 } },
				{ { 26, 42 }, { 29, 38 }, { 29, 33 }, { 28, 36 } },
				{ { 28, 36 }, { 25, 52 }, { 20, 68 }, { 12, 74 } },
			},
		},
	},
	["_"] = {
		w = 28,
		strokes = {
			{
				{ { 3, 79 }, { 11, 79 }, { 19, 79 }, { 25, 79 } },
			},
		},
	},
	["-"] = {
		w = 22,
		strokes = {
			{
				{ { 4, 56 }, { 9, 56 }, { 14, 56 }, { 18, 56 } },
			},
		},
	},
	["."] = {
		w = 14,
		strokes = {
			{
				{ { 6, 72 }, { 7, 72 }, { 8, 73 }, { 7, 74 } },
			},
		},
	},
	[" "] = {
		w = 26,
		strokes = {},
	},
}

local DIACRITIC_MAP = {
	["á"] = { "a", "acute" }, ["à"] = { "a", "grave" }, ["ả"] = { "a", "hook" }, ["ã"] = { "a", "tilde" }, ["ạ"] = { "a", "dot" },
	["ă"] = { "a", "breve" }, ["ắ"] = { "a", "acute" }, ["ằ"] = { "a", "grave" }, ["ẳ"] = { "a", "hook" }, ["ẵ"] = { "a", "tilde" }, ["ặ"] = { "a", "dot" },
	["â"] = { "a", "hat" },   ["ấ"] = { "a", "hat" },   ["ầ"] = { "a", "hat" },   ["ẩ"] = { "a", "hat" },   ["ẫ"] = { "a", "hat" },   ["ậ"] = { "a", "hat" },
	["Á"] = { "A", "acute" }, ["À"] = { "A", "grave" }, ["Ả"] = { "A", "hook" }, ["Ã"] = { "A", "tilde" }, ["Ạ"] = { "A", "dot" },
	["Ă"] = { "A", "breve" }, ["Â"] = { "A", "hat" },
	["é"] = { "e", "acute" }, ["è"] = { "e", "grave" }, ["ẻ"] = { "e", "hook" }, ["ẽ"] = { "e", "tilde" }, ["ẹ"] = { "e", "dot" },
	["ê"] = { "e", "hat" },   ["ế"] = { "e", "hat" },   ["ề"] = { "e", "hat" },   ["ể"] = { "e", "hat" },   ["ễ"] = { "e", "hat" },   ["ệ"] = { "e", "hat" },
	["É"] = { "E", "acute" }, ["È"] = { "E", "grave" }, ["Ê"] = { "E", "hat" },
	["í"] = { "i", "acute" }, ["ì"] = { "i", "grave" }, ["ỉ"] = { "i", "hook" }, ["ĩ"] = { "i", "tilde" }, ["ị"] = { "i", "dot" },
	["ó"] = { "o", "acute" }, ["ò"] = { "o", "grave" }, ["ỏ"] = { "o", "hook" }, ["õ"] = { "o", "tilde" }, ["ọ"] = { "o", "dot" },
	["ô"] = { "o", "hat" },   ["ố"] = { "o", "hat" },   ["ồ"] = { "o", "hat" },   ["ổ"] = { "o", "hat" },   ["ỗ"] = { "o", "hat" },   ["ộ"] = { "o", "hat" },
	["ơ"] = { "o", "acute" }, ["ớ"] = { "o", "acute" }, ["ờ"] = { "o", "grave" }, ["ở"] = { "o", "hook" }, ["ỡ"] = { "o", "tilde" }, ["ợ"] = { "o", "dot" },
	["ú"] = { "u", "acute" }, ["ù"] = { "u", "grave" }, ["ủ"] = { "u", "hook" }, ["ũ"] = { "u", "tilde" }, ["ụ"] = { "u", "dot" },
	["ư"] = { "u", "acute" }, ["ứ"] = { "u", "acute" }, ["ừ"] = { "u", "grave" }, ["ử"] = { "u", "hook" }, ["ữ"] = { "u", "tilde" }, ["ự"] = { "u", "dot" },
	["ý"] = { "y", "acute" }, ["ỳ"] = { "y", "grave" }, ["ỷ"] = { "y", "hook" }, ["ỹ"] = { "y", "tilde" }, ["ỵ"] = { "y", "dot" },
	["đ"] = { "d", "bar" },   ["Đ"] = { "D", "bar" },
}

local function makeAccentStroke(kind, cx, isUpper)
	local topY = isUpper and 6 or 32
	if kind == "acute" then
		return { { { cx + 5, topY - 4 }, { cx + 2, topY - 1 }, { cx - 1, topY + 2 }, { cx - 3, topY + 4 } } }
	elseif kind == "grave" then
		return { { { cx - 4, topY - 4 }, { cx - 1, topY - 1 }, { cx + 2, topY + 2 }, { cx + 4, topY + 4 } } }
	elseif kind == "hat" then
		return {
			{ { cx - 6, topY + 3 }, { cx - 3, topY - 1 }, { cx - 1, topY - 3 }, { cx + 1, topY - 4 } },
			{ { cx + 1, topY - 4 }, { cx + 3, topY - 2 }, { cx + 5, topY + 1 }, { cx + 7, topY + 3 } },
		}
	elseif kind == "breve" then
		return { { { cx - 6, topY - 2 }, { cx - 3, topY + 4 }, { cx + 3, topY + 4 }, { cx + 6, topY - 2 } } }
	elseif kind == "tilde" or kind == "hook" then
		return { { { cx - 6, topY + 2 }, { cx - 2, topY - 4 }, { cx + 2, topY + 4 }, { cx + 6, topY - 2 } } }
	elseif kind == "dot" then
		return { { { cx - 1, 82 }, { cx, 82 }, { cx + 1, 83 }, { cx, 84 } } }
	elseif kind == "bar" then
		return { { { cx - 8, 36 }, { cx - 2, 35 }, { cx + 4, 34 }, { cx + 10, 34 } } }
	end
	return nil
end

local function evalCubic(p0, p1, p2, p3, t)
	local u = 1 - t
	local tt = t * t
	local uu = u * u
	local uuu = uu * u
	local ttt = tt * t
	local x = uuu * p0[1] + 3 * uu * t * p1[1] + 3 * u * tt * p2[1] + ttt * p3[1]
	local y = uuu * p0[2] + 3 * uu * t * p1[2] + 3 * u * tt * p2[2] + ttt * p3[2]
	return x, y
end

local function splitUtf8Chars(str)
	local chars = {}
	if utf8 and utf8.codes then
		local ok = pcall(function()
			for _, cp in utf8.codes(str) do
				table.insert(chars, utf8.char(cp))
			end
		end)
		if ok and #chars > 0 then
			return chars
		end
	end
	for i = 1, #str do
		table.insert(chars, string.sub(str, i, i))
	end
	return chars
end

-- =========================================================================
-- 2. HIGH-DENSITY ARC-LENGTH PATH SAMPLER
-- =========================================================================
function CursiveDraw.BuildPaths(text, options)
	options = options or {}
	local maxChars = tonumber(options.MaxChars) or 26
	local rawChars = splitUtf8Chars(tostring(text or ""))
	if #rawChars > maxChars then
		local trimmed = {}
		for i = 1, maxChars - 1 do
			trimmed[i] = rawChars[i]
		end
		table.insert(trimmed, ".")
		rawChars = trimmed
	end

	local paths = {}
	local deferredMarks = {}
	local cursorX = 0
	local prevJoinOut = nil

	for idx, ch in ipairs(rawChars) do
		local accentKind = nil
		local mapped = DIACRITIC_MAP[ch]
		if mapped then
			ch = mapped[1]
			accentKind = mapped[2]
		end

		local glyph = GLYPHS[ch]
		if not glyph then
			local lower = string.lower(ch)
			glyph = GLYPHS[lower] or GLYPHS[" "]
		end

		local isSpace = (ch == " ")
		local isLower = (string.match(ch, "^[a-z]$") ~= nil)
		local ox = cursorX

		if isSpace then
			for _, mPath in ipairs(deferredMarks) do
				table.insert(paths, mPath)
			end
			deferredMarks = {}
			prevJoinOut = nil
			cursorX = cursorX + glyph.w
		else
			local canJoin = (prevJoinOut ~= nil) and (glyph.joinIn ~= nil) and isLower and #glyph.strokes > 0
			local firstStroke = glyph.strokes[1]

			if canJoin and firstStroke and #firstStroke > 0 then
				local pStart = prevJoinOut
				local firstBez = firstStroke[1]
				local targetX = ox + firstBez[1][1]
				local targetY = firstBez[1][2]
				local dx = targetX - pStart[1]
				local dy = targetY - pStart[2]
				local dist = math.sqrt(dx * dx + dy * dy)

				local activePath = paths[#paths]
				if activePath and dist > 2.5 and dist < 44 then
					table.insert(activePath, {
						{ pStart[1], pStart[2] },
						{ pStart[1] + dx * 0.42, pStart[2] + math.max(2, dy * 0.25) },
						{ targetX - dx * 0.35, targetY - dy * 0.25 },
						{ targetX, targetY },
					})
				end

				for sIdx, stroke in ipairs(glyph.strokes) do
					local destPath = (sIdx == 1 and activePath) or {}
					if not (sIdx == 1 and activePath) then
						table.insert(paths, destPath)
					end
					for _, bez in ipairs(stroke) do
						table.insert(destPath, {
							{ ox + bez[1][1], bez[1][2] },
							{ ox + bez[2][1], bez[2][2] },
							{ ox + bez[3][1], bez[3][2] },
							{ ox + bez[4][1], bez[4][2] },
						})
					end
				end
			else
				for _, stroke in ipairs(glyph.strokes) do
					local destPath = {}
					for _, bez in ipairs(stroke) do
						table.insert(destPath, {
							{ ox + bez[1][1], bez[1][2] },
							{ ox + bez[2][1], bez[2][2] },
							{ ox + bez[3][1], bez[3][2] },
							{ ox + bez[4][1], bez[4][2] },
						})
					end
					if #destPath > 0 then
						table.insert(paths, destPath)
					end
				end
			end

			if glyph.marks then
				for _, markStroke in ipairs(glyph.marks) do
					local mPath = {}
					for _, bez in ipairs(markStroke) do
						table.insert(mPath, {
							{ ox + bez[1][1], bez[1][2] },
							{ ox + bez[2][1], bez[2][2] },
							{ ox + bez[3][1], bez[3][2] },
							{ ox + bez[4][1], bez[4][2] },
						})
					end
					if #mPath > 0 then
						table.insert(deferredMarks, mPath)
					end
				end
			end

			if accentKind then
				local isUpper = (string.match(ch, "^[A-Z]$") ~= nil)
				local aStroke = makeAccentStroke(accentKind, ox + glyph.w * 0.52, isUpper)
				if aStroke then
					table.insert(deferredMarks, aStroke)
				end
			end

			prevJoinOut = glyph.joinOut and { ox + glyph.joinOut[1], glyph.joinOut[2] } or nil
			local kern = (not isLower and rawChars[idx + 1] and string.match(rawChars[idx + 1], "^[a-z]$")) and -3 or 0
			cursorX = cursorX + glyph.w + kern
		end
	end

	for _, mPath in ipairs(deferredMarks) do
		table.insert(paths, mPath)
	end

	local segments = {}
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local totalArc = 0
	local stepsPerBez = tonumber(options.StepsPerBezier) or 10

	for _, pathBezs in ipairs(paths) do
		local pts = {}
		for bIdx, bez in ipairs(pathBezs) do
			local startK = (bIdx == 1) and 0 or 1
			for k = startK, stepsPerBez do
				local t = k / stepsPerBez
				local x, y = evalCubic(bez[1], bez[2], bez[3], bez[4], t)
				table.insert(pts, { x, y })
				if x < minX then minX = x end
				if x > maxX then maxX = x end
				if y < minY then minY = y end
				if y > maxY then maxY = y end
			end
		end

		local pathCount = #pts
		for i = 1, pathCount - 1 do
			local p0 = pts[i]
			local p1 = pts[i + 1]
			local dx = p1[1] - p0[1]
			local dy = p1[2] - p0[2]
			local segLen = math.sqrt(dx * dx + dy * dy)
			if segLen > 0.04 then
				local u = (i - 1) / math.max(pathCount - 2, 1)
				-- Lush Apple iPadOS fountain-pen weight (confident bold downstroke, silky slender upstroke)
				local sinDir = dy / segLen
				local pressure = 0.88 + 0.34 * math.max(0, sinDir)
				local taperIn = math.min(1, u / 0.05)
				local taperOut = math.min(1, (1 - u) / 0.06)
				local taper = 0.62 + 0.38 * math.min(taperIn, taperOut)
				local weight = pressure * taper

				table.insert(segments, {
					x0 = p0[1],
					y0 = p0[2],
					x1 = p1[1],
					y1 = p1[2],
					dx = dx,
					dy = dy,
					len = segLen,
					angle = math.deg(math.atan2(dy, dx)),
					weight = weight,
					arcStart = totalArc,
					arcEnd = totalArc + segLen,
				})
				totalArc = totalArc + segLen
			end
		end
	end

	if minX == math.huge then
		minX, maxX, minY, maxY = 0, 100, 0, 100
	end

	return {
		Segments = segments,
		TotalArc = math.max(totalArc, 1),
		MinX = minX,
		MaxX = maxX,
		MinY = minY,
		MaxY = maxY,
		Width = math.max(maxX - minX, 1),
		Height = math.max(maxY - minY, 1),
	}
end

-- =========================================================================
-- 3. SUB-PIXEL SIGNED-DISTANCE-FIELD (SDF) ANTI-ALIASED RASTERIZER
--    Renders silky-smooth anti-aliased capsules into a 1-byte/pixel alpha buffer
--    with zero overlap seam artifacts (max-alpha SDF blending!)
-- =========================================================================
local function stampCapsuleSDF(alphaBuf, bufW, bufH, x0, y0, x1, y1, radius)
	local dx = x1 - x0
	local dy = y1 - y0
	local len2 = dx * dx + dy * dy
	local feather = 1.15
	local outerR = radius + feather
	local pad = math.ceil(outerR) + 1

	local minX = math.max(0, math.floor(math.min(x0, x1) - pad))
	local maxX = math.min(bufW - 1, math.ceil(math.max(x0, x1) + pad))
	local minY = math.max(0, math.floor(math.min(y0, y1) - pad))
	local maxY = math.min(bufH - 1, math.ceil(math.max(y0, y1) + pad))

	local invLen2 = len2 > 1e-6 and (1 / len2) or 0
	local invFeather = 1 / feather

	for py = minY, maxY do
		local rowBase = py * bufW
		local rdy = py + 0.5 - y0
		for px = minX, maxX do
			local rdx = px + 0.5 - x0
			local t = (rdx * dx + rdy * dy) * invLen2
			if t < 0 then
				t = 0
			elseif t > 1 then
				t = 1
			end
			local cx = rdx - t * dx
			local cy = rdy - t * dy
			local dist = math.sqrt(cx * cx + cy * cy)
			if dist < outerR then
				local cov
				if dist <= radius then
					cov = 255
				else
					local s = 1 - (dist - radius) * invFeather
					-- Smoothstep anti-aliased edge
					local ss = s * s * (3 - 2 * s)
					cov = math.floor(ss * 255 + 0.5)
				end
				if cov > 0 then
					local idx = rowBase + px
					local cur = buffer.readu8(alphaBuf, idx)
					if cov > cur then
						buffer.writeu8(alphaBuf, idx, cov)
					end
				end
			end
		end
	end
end

-- =========================================================================
-- 4. PURE LUAU FAST RFC-1950/1951 RGBA8 PNG ENCODER (ZERO EXTERNAL DEPS!)
--    Produces 100% spec-compliant PNG bytes in ~10-20ms using native Luau buffer
-- =========================================================================
local CRC_TABLE = nil
local function getCrcTable()
	if CRC_TABLE then
		return CRC_TABLE
	end
	local tbl = {}
	for n = 0, 255 do
		local c = n
		for _ = 1, 8 do
			if bit32.band(c, 1) ~= 0 then
				c = bit32.bxor(0xEDB88320, bit32.rshift(c, 1))
			else
				c = bit32.rshift(c, 1)
			end
		end
		tbl[n] = c
	end
	CRC_TABLE = tbl
	return tbl
end

local function writeBE32(buf, pos, val)
	buffer.writeu8(buf, pos, bit32.band(bit32.rshift(val, 24), 0xFF))
	buffer.writeu8(buf, pos + 1, bit32.band(bit32.rshift(val, 16), 0xFF))
	buffer.writeu8(buf, pos + 2, bit32.band(bit32.rshift(val, 8), 0xFF))
	buffer.writeu8(buf, pos + 3, bit32.band(val, 0xFF))
end

local function crc32Buffer(buf, startPos, length)
	local tbl = getCrcTable()
	local c = 0xFFFFFFFF
	local endPos = startPos + length - 1
	for i = startPos, endPos do
		local b = buffer.readu8(buf, i)
		c = bit32.bxor(tbl[bit32.band(bit32.bxor(c, b), 0xFF)], bit32.rshift(c, 8))
	end
	return bit32.bxor(c, 0xFFFFFFFF)
end

-- Encodes a 1-byte/pixel alpha atlas (W x H) into a pure-white (#FFFFFF + alpha) RGBA8 PNG string
local function encodeWhiteAlphaPNG(atlasAlpha, width, height)
	local rowBytes = 1 + width * 4 -- 1 filter byte (0) + RGBA pixels
	local rawLen = rowBytes * height
	local maxBlock = 65535
	local numBlocks = math.ceil(rawLen / maxBlock)
	local zlibLen = 2 + rawLen + numBlocks * 5 + 4

	-- PNG layout: 8 sig + 25 IHDR + (12 + zlibLen) IDAT + 12 IEND
	local totalSize = 8 + 25 + 12 + zlibLen + 12
	local out = buffer.create(totalSize)
	local pos = 0

	-- 1. PNG Signature
	local sig = { 137, 80, 78, 71, 13, 10, 26, 10 }
	for i = 1, 8 do
		buffer.writeu8(out, pos, sig[i])
		pos = pos + 1
	end

	-- 2. IHDR Chunk (13 bytes payload)
	writeBE32(out, pos, 13)
	pos = pos + 4
	local ihdrTypeStart = pos
	buffer.writestring(out, pos, "IHDR")
	pos = pos + 4
	writeBE32(out, pos, width)
	pos = pos + 4
	writeBE32(out, pos, height)
	pos = pos + 4
	buffer.writeu8(out, pos, 8) -- bit depth 8
	buffer.writeu8(out, pos + 1, 6) -- color type 6 = RGBA
	buffer.writeu8(out, pos + 2, 0) -- compression
	buffer.writeu8(out, pos + 3, 0) -- filter
	buffer.writeu8(out, pos + 4, 0) -- interlace
	pos = pos + 5
	writeBE32(out, pos, crc32Buffer(out, ihdrTypeStart, 17))
	pos = pos + 4

	-- 3. IDAT Chunk (RFC 1950 zlib header + RFC 1951 stored deflate blocks + Adler32)
	writeBE32(out, pos, zlibLen)
	pos = pos + 4
	local idatTypeStart = pos
	buffer.writestring(out, pos, "IDAT")
	pos = pos + 4

	-- Zlib header (CM=8, CINFO=7, FCHECK so (0x78*256 + 0x01) % 31 == 0)
	buffer.writeu8(out, pos, 0x78)
	buffer.writeu8(out, pos + 1, 0x01)
	pos = pos + 2

	-- Build raw scanline stream first into a scratch buffer for blazing-fast Adler32 & block copy
	-- (Luau float64 has 53 bits of exact integer precision, so modulo 65521 once per 1020px row is 100% exact!)
	local rawBuf = buffer.create(rawLen)
	local a1, a2 = 1, 0
	local srcIdx = 0
	local dstIdx = 0
	for _ = 0, height - 1 do
		-- Filter byte = 0
		buffer.writeu8(rawBuf, dstIdx, 0)
		a2 = a2 + a1
		dstIdx = dstIdx + 1

		for _ = 0, width - 1 do
			local a = buffer.readu8(atlasAlpha, srcIdx)
			srcIdx = srcIdx + 1
			if a > 0 then
				-- Pure white (#FFFFFF) RGB + anti-aliased alpha (zero dark fringe on bilinear filter!)
				buffer.writeu32(rawBuf, dstIdx, bit32.bor(0x00FFFFFF, bit32.lshift(a, 24)))
				-- Fast unrolled Adler32 for 4 bytes: 255, 255, 255, a
				a1 = a1 + 255
				a2 = a2 + a1
				a1 = a1 + 255
				a2 = a2 + a1
				a1 = a1 + 255
				a2 = a2 + a1
				a1 = a1 + a
				a2 = a2 + a1
			else
				-- Transparent white (255,255,255,0) prevents dark halo edges during GPU bilinear sampling!
				buffer.writeu32(rawBuf, dstIdx, 0x00FFFFFF)
				a1 = a1 + 255
				a2 = a2 + a1
				a1 = a1 + 255
				a2 = a2 + a1
				a1 = a1 + 255
				a2 = a2 + a1
				a2 = a2 + a1
			end
			dstIdx = dstIdx + 4
		end
		a1 = a1 % 65521
		a2 = a2 % 65521
	end

	-- Copy rawBuf into RFC-1951 stored deflate blocks
	local rawOffset = 0
	for b = 1, numBlocks do
		local remaining = rawLen - rawOffset
		local bLen = math.min(maxBlock, remaining)
		local isLast = (b == numBlocks) and 1 or 0
		local nLen = bit32.bxor(bLen, 0xFFFF)

		buffer.writeu8(out, pos, isLast)
		buffer.writeu8(out, pos + 1, bit32.band(bLen, 0xFF))
		buffer.writeu8(out, pos + 2, bit32.band(bit32.rshift(bLen, 8), 0xFF))
		buffer.writeu8(out, pos + 3, bit32.band(nLen, 0xFF))
		buffer.writeu8(out, pos + 4, bit32.band(bit32.rshift(nLen, 8), 0xFF))
		pos = pos + 5

		buffer.copy(out, pos, rawBuf, rawOffset, bLen)
		pos = pos + bLen
		rawOffset = rawOffset + bLen
	end

	-- Adler32 checksum
	local adler = bit32.bor(bit32.lshift(a2 % 65521, 16), a1 % 65521)
	writeBE32(out, pos, adler)
	pos = pos + 4

	-- IDAT CRC32
	writeBE32(out, pos, crc32Buffer(out, idatTypeStart, 4 + zlibLen))
	pos = pos + 4

	-- 4. IEND Chunk
	writeBE32(out, pos, 0)
	pos = pos + 4
	local iendTypeStart = pos
	buffer.writestring(out, pos, "IEND")
	pos = pos + 4
	writeBE32(out, pos, crc32Buffer(out, iendTypeStart, 4))

	return buffer.tostring(out)
end

-- =========================================================================
-- 5. TIER 1 (EditableImage) + TIER 2 (Pure-Luau PNG Spritesheet) + TIER 3
-- =========================================================================
local CachedPngSheets = {}

local function generateSpritesheetPNG(text, data)
	-- 3x8 = 24 progressive frames inside 1020x624 (strictly <= 1024x1024 GPU cap!)
	-- Each cell is 340x78 with 1px bleed-safe gutter -> 338x76 inner rect!
	local COLS = 3
	local ROWS = 8
	local TOTAL_FRAMES = COLS * ROWS
	local CELL_W = 340
	local CELL_H = 78
	local ATLAS_W = COLS * CELL_W -- 1020
	local ATLAS_H = ROWS * CELL_H -- 624

	local padX = 12
	local padY = 8
	local innerW = CELL_W - padX * 2
	local innerH = CELL_H - padY * 2

	local fitScale = math.min(innerH / math.max(data.Height + 6, 62), innerW / math.max(data.Width + 6, 1))
	local offX = (CELL_W - data.Width * fitScale) * 0.5 - data.MinX * fitScale
	local offY = (CELL_H - data.Height * fitScale) * 0.5 - data.MinY * fitScale

	-- Crisp, airy Apple iPadOS fountain-pen radius (plush curves with open inner loops on e, l, o, a, h, k)
	local baseRadius = math.clamp(2.65 * fitScale, 1.55, 2.95)

	local frameAlpha = buffer.create(CELL_W * CELL_H)
	local atlasAlpha = buffer.create(ATLAS_W * ATLAS_H)

	local segs = data.Segments
	local totalArc = data.TotalArc
	local segCursor = 1
	local segCount = #segs

	for f = 0, TOTAL_FRAMES - 1 do
		local targetArc = (f / (TOTAL_FRAMES - 1)) * totalArc

		-- Incrementally stamp all newly reached SDF capsules into running frameAlpha!
		while segCursor <= segCount and segs[segCursor].arcEnd <= targetArc do
			local s = segs[segCursor]
			stampCapsuleSDF(
				frameAlpha,
				CELL_W,
				CELL_H,
				s.x0 * fitScale + offX,
				s.y0 * fitScale + offY,
				s.x1 * fitScale + offX,
				s.y1 * fitScale + offY,
				baseRadius * s.weight
			)
			segCursor = segCursor + 1
		end

		-- Copy frameAlpha into cell (col, row) of atlasAlpha
		local col = f % COLS
		local row = math.floor(f / COLS)
		local dstColX = col * CELL_W
		local dstRowY = row * CELL_H
		for y = 1, CELL_H - 2 do
			buffer.copy(atlasAlpha, (dstRowY + y) * ATLAS_W + dstColX + 1, frameAlpha, y * CELL_W + 1, CELL_W - 2)
		end
	end

	return encodeWhiteAlphaPNG(atlasAlpha, ATLAS_W, ATLAS_H), {
		Cols = COLS,
		Rows = ROWS,
		Total = TOTAL_FRAMES,
		CellW = CELL_W,
		CellH = CELL_H,
		InnerSize = Vector2.new(CELL_W - 2, CELL_H - 2),
	}
end

local function createEditableImageRenderer(text, data, opts, Canvas)
	if type(buffer) ~= "table" or type(Content) ~= "table" or typeof(Content.fromObject) ~= "function" then
		return nil
	end
	local TEX_W = 512
	local TEX_H = 112
	local okCreate, edImg = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(TEX_W, TEX_H) })
	end)
	if not okCreate or not edImg then
		return nil
	end

	local imgLabel = New("ImageLabel", {
		Name = "EditableCursiveImage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ImageColor3 = opts.Color or Color3.fromHex("#FFFFFF"),
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 2,
		Parent = Canvas,
	})

	local okBind = pcall(function()
		imgLabel.ImageContent = Content.fromObject(edImg)
	end)
	if not okBind then
		pcall(function()
			edImg:Destroy()
		end)
		imgLabel:Destroy()
		return nil
	end

	local padX = 18
	local padY = 12
	local fitScale = math.min((TEX_H - padY * 2) / math.max(data.Height + 6, 62), (TEX_W - padX * 2) / math.max(data.Width + 6, 1))
	local offX = (TEX_W - data.Width * fitScale) * 0.5 - data.MinX * fitScale
	local offY = (TEX_H - data.Height * fitScale) * 0.5 - data.MinY * fitScale
	local baseRadius = math.clamp(2.7 * fitScale, 2.0, 4.1)

	local alphaBuf = buffer.create(TEX_W * TEX_H)
	local rgbaBuf = buffer.create(TEX_W * TEX_H * 4)
	-- Initialize white transparent RGB (255,255,255,0) for clean GPU bilinear edges
	for i = 0, TEX_W * TEX_H - 1 do
		buffer.writeu32(rgbaBuf, i * 4, 0x00FFFFFF)
	end

	local segs = data.Segments
	local totalArc = data.TotalArc
	local segCursor = 1
	local lastProgress = -1
	local sizeVec = Vector2.new(TEX_W, TEX_H)
	local destroyed = false

	pcall(function()
		edImg:WritePixelsBuffer(Vector2.zero, sizeVec, rgbaBuf)
	end)

	local handle = {
		Canvas = Canvas,
		RendererMode = "EditableImage",
		SegmentCount = #segs,
		Width = Canvas.Size.X.Offset,
		Height = Canvas.Size.Y.Offset,
		Text = tostring(text or ""),
	}

	function handle:SetProgress(progress)
		if destroyed then
			return
		end
		local p = math.clamp(tonumber(progress) or 0, 0, 1)
		if math.abs(p - lastProgress) < 0.0005 then
			return
		end
		if p < lastProgress then
			buffer.fill(alphaBuf, 0, 0, TEX_W * TEX_H)
			for i = 0, TEX_W * TEX_H - 1 do
				buffer.writeu32(rgbaBuf, i * 4, 0x00FFFFFF)
			end
			segCursor = 1
		end
		lastProgress = p

		local targetArc = p * totalArc
		local dirty = false
		while segCursor <= #segs and segs[segCursor].arcEnd <= targetArc do
			local s = segs[segCursor]
			stampCapsuleSDF(
				alphaBuf,
				TEX_W,
				TEX_H,
				s.x0 * fitScale + offX,
				s.y0 * fitScale + offY,
				s.x1 * fitScale + offX,
				s.y1 * fitScale + offY,
				baseRadius * s.weight
			)
			segCursor = segCursor + 1
			dirty = true
		end

		if dirty then
			for i = 0, TEX_W * TEX_H - 1 do
				local a = buffer.readu8(alphaBuf, i)
				if a > 0 then
					buffer.writeu8(rgbaBuf, i * 4 + 3, a)
				end
			end
			pcall(function()
				edImg:WritePixelsBuffer(Vector2.zero, sizeVec, rgbaBuf)
			end)
		end
	end

	function handle:SetColor(newColor)
		imgLabel.ImageColor3 = newColor
	end

	function handle:Destroy()
		destroyed = true
		pcall(function()
			edImg:Destroy()
		end)
		if Canvas and Canvas.Parent then
			Canvas:Destroy()
		end
	end

	return handle
end

local function createPngSpritesheetRenderer(text, data, opts, Canvas)
	if type(buffer) ~= "table" or typeof(writefile) ~= "function" or typeof(getcustomasset) ~= "function" then
		return nil
	end

	local cacheKey = "ks_cursive_v3_" .. Creator.SanitizeFilename(tostring(text or "welcome"))
	local meta = {
		Cols = 3,
		Rows = 8,
		Total = 24,
		CellW = 340,
		CellH = 78,
		InnerSize = Vector2.new(338, 76),
	}

	local assetId = CachedPngSheets[cacheKey]
	if not assetId then
		local ok, resolved = pcall(function()
			local baseDir = "WindUI"
			local assetsDir = "WindUI/WelcomeAssets"
			if isfolder and makefolder then
				if not isfolder(baseDir) then
					makefolder(baseDir)
				end
				if not isfolder(assetsDir) then
					makefolder(assetsDir)
				end
			end

			local filePath = assetsDir .. "/" .. cacheKey .. ".png"
			local needGen = not (isfile and isfile(filePath))
			if not needGen and readfile then
				local rOk, existing = pcall(readfile, filePath)
				if not rOk or type(existing) ~= "string" or #existing < 1024 then
					needGen = true
				end
			end

			if needGen then
				local pngBytes, genMeta = generateSpritesheetPNG(text, data)
				meta = genMeta
				writefile(filePath, pngBytes)
			end

			if isfile and isfile(filePath) then
				return getcustomasset(filePath)
			end
			return nil
		end)
		if ok and type(resolved) == "string" and resolved ~= "" then
			assetId = resolved
			CachedPngSheets[cacheKey] = assetId
		else
			return nil
		end
	end

	local color = opts.Color or Color3.fromHex("#FFFFFF")
	local function getOffset(frameIdx)
		local idx = math.clamp(math.floor(frameIdx), 0, meta.Total - 1)
		local col = idx % meta.Cols
		local row = math.floor(idx / meta.Cols)
		return Vector2.new(col * meta.CellW + 1, row * meta.CellH + 1)
	end

	-- Aspect-locked stage (338:76) so anti-aliased calligraphy NEVER stretches!
	local Stage = New("Frame", {
		Name = "PngCursiveStage",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = Canvas,
	}, {
		New("UIAspectRatioConstraint", {
			AspectRatio = 338 / 76,
			AspectType = Enum.AspectType.FitWithinMaxSize,
			DominantAxis = Enum.DominantAxis.Width,
		}),
	})

	local SpriteA = New("ImageLabel", {
		Name = "CursiveStrokeA",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = assetId,
		ImageColor3 = color,
		ImageRectSize = meta.InnerSize,
		ImageRectOffset = getOffset(0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 2,
		Parent = Stage,
	})

	local SpriteB = New("ImageLabel", {
		Name = "CursiveStrokeB",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = assetId,
		ImageColor3 = color,
		ImageRectSize = meta.InnerSize,
		ImageRectOffset = getOffset(0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 3,
		Parent = Stage,
	})

	local lastProgress = -1
	local handle = {
		Canvas = Canvas,
		RendererMode = "PngSpritesheet",
		AssetId = assetId,
		SpriteA = SpriteA,
		SpriteB = SpriteB,
		SegmentCount = #data.Segments,
		Width = Canvas.Size.X.Offset,
		Height = Canvas.Size.Y.Offset,
		Text = tostring(text or ""),
	}

	function handle:SetProgress(progress)
		local p = math.clamp(tonumber(progress) or 0, 0, 1)
		if math.abs(p - lastProgress) < 0.0005 then
			return
		end
		lastProgress = p

		if p <= 0.001 then
			SpriteA.ImageTransparency = 1
			SpriteB.ImageTransparency = 1
			return
		end

		if p >= 0.999 then
			SpriteA.ImageRectOffset = getOffset(meta.Total - 1)
			SpriteA.ImageTransparency = 0
			SpriteB.ImageTransparency = 1
			return
		end

		local pos = p * (meta.Total - 1)
		local f0 = math.clamp(math.floor(pos), 0, meta.Total - 1)
		local f1 = math.clamp(f0 + 1, 0, meta.Total - 1)
		local frac = pos - f0

		-- Exact Porter-Duff zero-pulse 60 FPS cross-fade between anti-aliased frames
		SpriteA.ImageRectOffset = getOffset(f0)
		SpriteB.ImageRectOffset = getOffset(f1)
		SpriteA.ImageTransparency = 0
		SpriteB.ImageTransparency = 1 - math.clamp(frac, 0, 1)
	end

	function handle:SetColor(newColor)
		SpriteA.ImageColor3 = newColor
		SpriteB.ImageColor3 = newColor
	end

	function handle:Destroy()
		if Canvas and Canvas.Parent then
			Canvas:Destroy()
		end
	end

	return handle
end

-- Expose PNG generator for offline inspection & tests
CursiveDraw._GenerateSpritesheetPNG = generateSpritesheetPNG

function CursiveDraw.CreateCanvas(text, opts)
	opts = opts or {}
	local maxWidth = tonumber(opts.MaxWidth) or 340
	local targetHeight = tonumber(opts.Height) or 56
	local color = opts.Color or Color3.fromHex("#FFFFFF")

	local data = CursiveDraw.BuildPaths(text, {
		MaxChars = opts.MaxChars or 26,
		StepsPerBezier = opts.StepsPerBezier or 10,
	})

	local Canvas = New("Frame", {
		Name = opts.Name or "CursiveCalligraphyCanvas",
		Size = UDim2.fromOffset(maxWidth, targetHeight),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = opts.Parent,
	})

	-- Tier 1: Try native Roblox EditableImage (2x Retina live 60 FPS GPU texture)
	if opts.DisableEditableImage ~= true then
		local edHandle = createEditableImageRenderer(text, data, opts, Canvas)
		if edHandle then
			return edHandle
		end
	end

	-- Tier 2: Pure Luau Anti-Aliased 24-Frame PNG Spritesheet via writefile + getcustomasset (100% Delta Android!)
	if opts.DisablePngSpritesheet ~= true then
		local pngHandle = createPngSpritesheetRenderer(text, data, opts, Canvas)
		if pngHandle then
			return pngHandle
		end
	end

	-- Tier 3: Emergency Vector Fallback (only if neither EditableImage nor getcustomasset is available)
	local scaleByH = targetHeight / math.max(data.Height + 10, 62)
	local scaleByW = maxWidth / math.max(data.Width + 12, 1)
	local fitScale = math.min(scaleByH, scaleByW)
	local strokePx = math.clamp(3.2 * (fitScale / 0.58), 2.2, 4.0)
	local offX = (maxWidth - data.Width * fitScale) * 0.5 - data.MinX * fitScale
	local offY = (targetHeight - data.Height * fitScale) * 0.5 - data.MinY * fitScale

	local segFrames = {}
	for i, s in ipairs(data.Segments) do
		local x0 = s.x0 * fitScale + offX
		local y0 = s.y0 * fitScale + offY
		local x1 = s.x1 * fitScale + offX
		local y1 = s.y1 * fitScale + offY
		local lenPx = s.len * fitScale
		local thick = math.max(2.0, strokePx * s.weight)
		local f = New("Frame", {
			Name = "S" .. tostring(i),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset((x0 + x1) * 0.5, (y0 + y1) * 0.5),
			Size = UDim2.fromOffset(lenPx + thick, thick),
			Rotation = s.angle,
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 2,
			Parent = Canvas,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		segFrames[i] = {
			Frame = f,
			x0 = x0,
			y0 = y0,
			x1 = x1,
			y1 = y1,
			lenPx = lenPx,
			thick = thick,
			arcStart = s.arcStart,
			arcEnd = s.arcEnd,
			arcLen = s.len,
			done = false,
		}
	end

	local totalArc = data.TotalArc
	local lastProgress = -1
	local handle = {
		Canvas = Canvas,
		RendererMode = "VectorFallback",
		SegmentCount = #segFrames,
		Width = maxWidth,
		Height = targetHeight,
		Text = tostring(text or ""),
	}

	function handle:SetProgress(progress)
		local p = math.clamp(tonumber(progress) or 0, 0, 1)
		if math.abs(p - lastProgress) < 0.0005 then
			return
		end
		lastProgress = p
		local targetArc = p * totalArc
		for i = 1, #segFrames do
			local sf = segFrames[i]
			if targetArc >= sf.arcEnd then
				if not sf.done then
					sf.done = true
					sf.Frame.Visible = true
					sf.Frame.Position = UDim2.fromOffset((sf.x0 + sf.x1) * 0.5, (sf.y0 + sf.y1) * 0.5)
					sf.Frame.Size = UDim2.fromOffset(sf.lenPx + sf.thick, sf.thick)
				end
			elseif targetArc > sf.arcStart then
				sf.done = false
				local frac = math.clamp((targetArc - sf.arcStart) / math.max(sf.arcLen, 0.001), 0, 1)
				local curX = sf.x0 + (sf.x1 - sf.x0) * frac
				local curY = sf.y0 + (sf.y1 - sf.y0) * frac
				sf.Frame.Visible = true
				sf.Frame.Position = UDim2.fromOffset((sf.x0 + curX) * 0.5, (sf.y0 + curY) * 0.5)
				sf.Frame.Size = UDim2.fromOffset(sf.lenPx * frac + sf.thick, sf.thick)
			else
				sf.done = false
				if sf.Frame.Visible then
					sf.Frame.Visible = false
				end
			end
		end
	end

	function handle:SetColor(newColor)
		for i = 1, #segFrames do
			segFrames[i].Frame.BackgroundColor3 = newColor
		end
	end

	function handle:Destroy()
		if Canvas and Canvas.Parent then
			Canvas:Destroy()
		end
	end

	return handle
end

return CursiveDraw
