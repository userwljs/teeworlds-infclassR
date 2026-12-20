#pragma once

#include <optional>
#include <type_traits>

#if CONF_LUA

// clang-format off
#include <lua.h>
#include <lualib.h>
#include <luaconf.h>
#include <LuaBridge/LuaBridge.h>
// clang-format on

int LuaErrorFunc(lua_State *L);

template<class... Args>
bool RunCallback(lua_State *L, const char *pName, Args &&...args)
{
	luabridge::LuaRef callback = luabridge::getGlobal(L, pName);
	if(!callback.isCallable())
		return false;

	return static_cast<bool>(callback.callWithHandler(LuaErrorFunc, std::forward<Args>(args)...));
}

template<typename ResultType, class... Args>
std::optional<ResultType> RunCallbackWithResult(lua_State *L, const char *pName, Args &&...args)
{
	luabridge::LuaRef callback = luabridge::getGlobal(L, pName);
	if(!callback.isCallable())
		return {};

	if constexpr(std::is_same_v<ResultType, bool>)
	{
		// bool conversions already map nil to false and never hit the registered
		// class value decoding path below.
		luabridge::TypeResult<bool> r = callback.callWithHandler<bool>(LuaErrorFunc, std::forward<Args>(args)...);

		if(!r)
			return std::nullopt;
		return *r;
	}
	else
	{
		// Decode the value through std::optional so a nil result becomes an empty optional.
		luabridge::TypeResult<std::optional<ResultType>> r = callback.callWithHandler<std::optional<ResultType>>(LuaErrorFunc, std::forward<Args>(args)...);

		if(!r)
			return std::nullopt;
		return *r;
	}
}

#else // CONF_LUA

template<class... Args>
bool RunCallback(lua_State *L, const char *pName, Args &&...args)
{
	return {};
}

template<typename ResultType, class... Args>
std::optional<ResultType> RunCallbackWithResult(lua_State *L, const char *pName, Args &&...args)
{
	return {};
}

#endif // CONF_LUA
