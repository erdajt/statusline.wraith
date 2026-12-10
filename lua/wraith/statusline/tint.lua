-- gives a logo one colour: the pictures are png with a palette, so the palette is written anew and its
-- checksum with it, and the shape, which is in the transparency, stays as drawn.
local M = {}

local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local values = {}
for index = 1, #alphabet do
	values[alphabet:byte(index)] = index - 1
end

local function decode(text)
	local out = {}
	for at = 1, #text, 4 do
		local a, b, c, d = text:byte(at, at + 3)
		local group = values[a] * 262144 + values[b] * 4096 + (values[c] or 0) * 64 + (values[d] or 0)
		local bytes = string.char(math.floor(group / 65536), math.floor(group / 256) % 256, group % 256)
		out[#out + 1] = bytes:sub(1, values[c] and (values[d] and 3 or 2) or 1)
	end
	return table.concat(out)
end

local function encode(data)
	local out = {}
	for at = 1, #data, 3 do
		local a, b, c = data:byte(at, at + 2)
		local group = a * 65536 + (b or 0) * 256 + (c or 0)
		local function letter(shift)
			local value = math.floor(group / shift) % 64 + 1
			return alphabet:sub(value, value)
		end
		out[#out + 1] = letter(262144) .. letter(4096) .. (b and letter(64) or "=") .. (c and letter(1) or "=")
	end
	return table.concat(out)
end

local nibbles = {}
for left = 0, 15 do
	for right = 0, 15 do
		local result, place, a, b = 0, 1, left, right
		for _ = 1, 4 do
			if a % 2 ~= b % 2 then
				result = result + place
			end
			a = math.floor(a / 2)
			b = math.floor(b / 2)
			place = place * 2
		end
		nibbles[left * 16 + right] = result
	end
end

-- xor works four bits at a time from a table: lua 5.1 has no operator for it. each step is a statement of
-- its own, because wraith's lua miscompiles them as one assignment.
local function xor(left, right)
	local result, place = 0, 1
	while left > 0 or right > 0 do
		result = result + nibbles[(left % 16) * 16 + right % 16] * place
		left = math.floor(left / 16)
		right = math.floor(right / 16)
		place = place * 16
	end
	return result
end

local remainders = {
	[0] = 0x00000000,
	0x1DB71064,
	0x3B6E20C8,
	0x26D930AC,
	0x76DC4190,
	0x6B6B51F4,
	0x4DB26158,
	0x5005713C,
	0xEDB88320,
	0xF00F9344,
	0xD6D6A3E8,
	0xCB61B38C,
	0x9B64C2B0,
	0x86D3D2D4,
	0xA00AE278,
	0xBDBDF21C,
}

-- checksum is the crc-32 a png keeps after each of its chunks, taken four bits at a time.
local function checksum(data)
	local crc = 0xFFFFFFFF
	for at = 1, #data do
		crc = xor(crc, data:byte(at))
		crc = xor(remainders[crc % 16], math.floor(crc / 16))
		crc = xor(remainders[crc % 16], math.floor(crc / 16))
	end
	return xor(crc, 0xFFFFFFFF)
end

local function number(data, at)
	local a, b, c, d = data:byte(at, at + 3)
	return ((a * 256 + b) * 256 + c) * 256 + d
end

local function word(value)
	return string.char(
		math.floor(value / 16777216) % 256,
		math.floor(value / 65536) % 256,
		math.floor(value / 256) % 256,
		value % 256
	)
end

-- palette reads the start of a picture and says how long its palette is, or nil for one that keeps none
-- where a png has it: after the header, whose length never changes.
local function palette(picture)
	local head = decode(picture:sub(1, 60))
	if #head < 45 or head:sub(38, 41) ~= "PLTE" then
		return nil
	end
	return number(head, 34), head
end

-- paint returns the picture with every colour of its palette set to the one given, or nil when it has no
-- palette to set. only the letters that hold the palette are read and written again; the rest stay as they are.
function M.paint(picture, colour)
	local r, g, b = tostring(colour):match("^#(%x%x)(%x%x)(%x%x)$")
	local size = palette(picture)
	if not r or not size then
		return nil
	end
	local letters = math.ceil((45 + size) / 3) * 4
	local data = decode(picture:sub(1, letters))
	local chunk = "PLTE" .. string.char(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)):rep(size / 3)
	return encode(data:sub(1, 37) .. chunk .. word(checksum(chunk)) .. data:sub(46 + size)) .. picture:sub(letters + 1)
end

-- shade is the colour a picture is drawn in: the first of its palette, which holds one colour throughout.
function M.shade(picture)
	local size, head = palette(picture)
	if not size or size < 3 then
		return nil
	end
	return string.format("#%02x%02x%02x", head:byte(42, 44))
end

return M
