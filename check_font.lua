-- Replace characters that the selected font does not have with Mincho
-- フォントに無い文字(空白で印刷される文字)を探し、明朝体で補うスクリプト
--
-- Usage: texlua check_font.lua INPUT.tex OUTPUT.tex
--
-- The font is taken from the class option in INPUT.tex, for example
-- \documentclass[mouhitsu]{jletteraddress}. Missing characters are written to
-- OUTPUT.tex as \fallbackfont{...}, and reported on stderr.

kpse.set_program_name("luatex")

local MINCHO = "HaranoAjiMincho-Regular.otf"

local function read_file(name)
  local f = assert(io.open(name, "rb"))
  local text = f:read("*a")
  f:close()
  return text
end

local function warn(...)
  io.stderr:write("Warning: ", string.format(...), "\n")
end

-- Returns a function that tells whether the font can print a character.
-- Some fonts have an entry for a character but no outline, so check both.
local function open_font(file)
  local path = kpse.find_file(file, "truetype fonts") or kpse.find_file(file, "opentype fonts")
  if not path then
    io.stderr:write("Error: font ", file, " not found. Run 'make build' to update the Docker image\n")
    os.exit(1)
  end
  local font = fontloader.open(path)
  return function(code)
    local id = font.map.map[code]
    if not id or id < 0 then return false end
    -- CID-keyed fonts such as Mincho have no top-level glyph list
    if font.subfonts then return true end
    if id >= font.glyphmax then return false end
    local box = font.glyphs[id].boundingbox
    return box[3] > box[1] or box[4] > box[2]
  end
end

local source = read_file(arg[1])
local option = source:match("\\documentclass%[(%a+)%]{jletteraddress}") or "mincho"
local file = read_file("jletteraddress.cls"):match("\\DeclareOption{" .. option .. "}{\\def\\jla@font{(.-)}}")

local in_mincho = open_font(MINCHO)
-- The file name is empty for the mincho option
local in_font = file and file ~= "" and open_font(file) or in_mincho
local reported = {}

local function convert(char)
  local code = utf8.codepoint(char)
  if code == 0x3000 or in_font(code) then return char end
  local usable = in_mincho(code)
  if not reported[code] then
    reported[code] = true
    if usable then
      warn("%s is not in the %s font. Mincho is used instead", char, option)
    else
      warn("%s (U+%04X) is not in any font and will not be printed correctly", char, code)
    end
  end
  return usable and "\\fallbackfont{" .. char .. "}" or char
end

local output = assert(io.open(arg[2], "wb"))
for line, newline in source:gmatch("([^\n]*)(\n?)") do
  if not line:match("^%s*%%") then
    line = line:gsub("[\xC2-\xF4][\x80-\xBF]+", convert)
  end
  output:write(line, newline)
end
output:close()
