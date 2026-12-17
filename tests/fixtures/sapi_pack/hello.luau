local M = {}

function M.handler(req)
	local name = (req and req.name) or "world"
	return 200, { greeting = "hello " .. tostring(name), ok = true }
end

return M
