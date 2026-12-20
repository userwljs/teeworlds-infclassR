#if CONF_LUA

#include <base/net.h>

#include <engine/console.h>
#include <engine/server.h>
#include <engine/storage.h>

#include <game/server/gamecontext.h>

#include "lua.h"
#include "luabinding.h"

int CLuaBinding::LuaPrintOverride(lua_State *L)
{
	int nargs = lua_gettop(L);
	if(nargs < 1)
		return luaL_error(L, "print expects 1 argument or more");

	// construct the message from all arguments
	char aMsg[512] = {0};
	for(int i = 1; i <= nargs; i++)
	{
		argcheck(lua_isstring(L, i) || lua_isnumber(L, i), i, "string or number");
		str_append(aMsg, lua_tostring(L, i), sizeof(aMsg));
		str_append(aMsg, "    ", sizeof(aMsg));
	}
	aMsg[str_length(aMsg) - 1] = '\0'; // remove the last tab character

	// pop all to clean up the stack
	lua_pop(L, nargs);

	CGameContext *pGameServer = CLua::ms_pCGameServer;
	pGameServer->Console()->Print(IConsole::OUTPUT_LEVEL_STANDARD, "lua", aMsg);
	// dbg_msg("lua", "%s", aMsg);

	return 0;
}

#endif // USE_LUA
