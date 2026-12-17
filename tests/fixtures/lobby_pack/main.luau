local M = {}

function M.on_join(user_id)
	Lobby.set_state("active")
	return { joined = user_id }
end

return M
