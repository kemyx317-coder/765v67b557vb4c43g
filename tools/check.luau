-- Offline check: compiles the built script (no game needed).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ok, err = pcall(luau.compile, fs.readFile(process.args[1]))
if not ok then
	print("COMPILE FAILED: " .. tostring(err))
	process.exit(1)
end
print("compiles")
