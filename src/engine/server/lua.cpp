#include <exception>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <string>

#include <engine/console.h>
#include <engine/server.h>
#include <engine/shared/config.h>
#include <engine/storage.h>

#include <base/dbg.h>
#include <base/io.h>
#include <base/str.h>

#include "lua.h"

#if CONF_LUA
// clang-format off
#include <lua.h>
#include <lualib.h>
#include <luaconf.h>
#include <luacode.h>
#include <Luau/Require.h>
#include <LuaBridge/LuaBridge.h>
// clang-format on
#endif

IServer *CLua::m_pServer = nullptr;
// CServer * CLua::ms_pCServer = nullptr;
// IGameServer * CLua::ms_pGameServer = nullptr;
CGameContext *CLua::ms_pCGameServer = nullptr;
CLua *CLua::ms_pStaticLua = nullptr;

struct SLuaRequireContext
{
	IStorage *m_pStorage = nullptr;
	std::string m_ModulePath;
	std::string m_FilePath;
	bool m_ModulePresent = false;
};

#if CONF_LUA
int LuaErrorFunc(lua_State *L)
{
	if(!lua_isstring(L, -1))
		CLua::HandleException("unknown error");
	else
		CLua::HandleException(lua_tostring(L, -1));

	lua_pop(L, 1); // remove error message
	lua_gc(L, LUA_GCCOLLECT, 0);

	return 0;
}

void LuaPanic(lua_State *L, int Err)
{
	dbg_msg("lua", "!! PANIC err=%d !!", Err);
	LuaErrorFunc(L);
}

static std::string LuaRequireNormalizePath(const std::string &Path)
{
	std::vector<std::string> Components;
	size_t Start = 0;
	while(Start <= Path.size())
	{
		size_t End = Path.find('/', Start);
		if(End == std::string::npos)
			End = Path.size();
		const std::string Component = Path.substr(Start, End - Start);
		if(!Component.empty() && Component != ".")
		{
			if(Component == "..")
			{
				if(!Components.empty())
					Components.pop_back();
			}
			else
			{
				Components.push_back(Component);
			}
		}
		if(End == Path.size())
			break;
		Start = End + 1;
	}
	std::string Result;
	for(const std::string &Component : Components)
	{
		if(!Result.empty())
			Result += '/';
		Result += Component;
	}
	return Result;
}

static std::string LuaRequireStripExtension(const std::string &Path)
{
	if(Path.size() >= 5 && Path.compare(Path.size() - 5, 5, ".luau") == 0)
		return Path.substr(0, Path.size() - 5);
	return Path;
}

enum class ELuaRequireResolution
{
	NotFound,
	Directory,
	Module,
};

static ELuaRequireResolution LuaRequireResolve(SLuaRequireContext *pCtx)
{
	pCtx->m_FilePath.clear();
	pCtx->m_ModulePresent = false;
	if(pCtx->m_pStorage == nullptr)
		return ELuaRequireResolution::NotFound;

	const std::string &ModulePath = pCtx->m_ModulePath;
	if(!ModulePath.empty())
	{
		for(const char *pSuffix : {".luau"})
		{
			const std::string Candidate = ModulePath + pSuffix;
			if(pCtx->m_pStorage->FileExists(Candidate.c_str(), IStorage::TYPE_ALL))
			{
				pCtx->m_FilePath = Candidate;
				pCtx->m_ModulePresent = true;
				return ELuaRequireResolution::Module;
			}
		}
	}

	const std::string Directory = ModulePath.empty() ? "." : ModulePath;
	if(pCtx->m_pStorage->FolderExists(Directory.c_str(), IStorage::TYPE_ALL))
	{
		for(const char *pInitSuffix : {"/init.luau"})
		{
			const std::string Candidate = ModulePath + pInitSuffix;
			if(pCtx->m_pStorage->FileExists(Candidate.c_str(), IStorage::TYPE_ALL))
			{
				pCtx->m_FilePath = Candidate;
				pCtx->m_ModulePresent = true;
				return ELuaRequireResolution::Module;
			}
		}
		pCtx->m_FilePath = ModulePath;
		return ELuaRequireResolution::Directory;
	}

	return ELuaRequireResolution::NotFound;
}

static luarequire_WriteResult LuaRequireWriteString(const std::string &Value, char *pBuffer, size_t BufferSize, size_t *pSizeOut)
{
	const size_t Size = Value.size() + 1;
	if(pSizeOut != nullptr)
		*pSizeOut = Size;
	if(BufferSize < Size)
		return WRITE_BUFFER_TOO_SMALL;
	memcpy(pBuffer, Value.c_str(), Size);
	return WRITE_SUCCESS;
}

static bool LuaRequireIsAllowed(lua_State *L, void *pCtx, const char *pChunkName)
{
	return pChunkName != nullptr && pChunkName[0] != '\0';
}

static luarequire_NavigateResult LuaRequireReset(lua_State *L, void *pCtxVoid, const char *pRequirerChunkName)
{
	SLuaRequireContext *pCtx = static_cast<SLuaRequireContext *>(pCtxVoid);
	if(pCtx == nullptr || pRequirerChunkName == nullptr)
		return NAVIGATE_NOT_FOUND;

	std::string ChunkName(pRequirerChunkName);
	if(!ChunkName.empty() && ChunkName[0] == '@')
		ChunkName.erase(0, 1);
	else if(ChunkName.empty() || ChunkName[0] == '=')
		ChunkName = "lua/script.luau";

	ChunkName = LuaRequireNormalizePath(ChunkName);
	ChunkName = LuaRequireStripExtension(ChunkName);
	if(ChunkName == "init")
		ChunkName.clear();
	else if(ChunkName.size() > 5 && ChunkName.compare(ChunkName.size() - 5, 5, "/init") == 0)
		ChunkName.erase(ChunkName.size() - 5);

	pCtx->m_ModulePath = ChunkName;
	LuaRequireResolve(pCtx);
	return NAVIGATE_SUCCESS;
}

static luarequire_NavigateResult LuaRequireJumpToAlias(lua_State *L, void *pCtx, const char *pPath)
{
	return NAVIGATE_NOT_FOUND;
}

static luarequire_NavigateResult LuaRequireToParent(lua_State *L, void *pCtxVoid)
{
	SLuaRequireContext *pCtx = static_cast<SLuaRequireContext *>(pCtxVoid);
	if(pCtx == nullptr || pCtx->m_ModulePath.empty())
		return NAVIGATE_NOT_FOUND;

	const size_t Pos = pCtx->m_ModulePath.find_last_of('/');
	if(Pos == std::string::npos)
		pCtx->m_ModulePath.clear();
	else
		pCtx->m_ModulePath.erase(Pos);

	LuaRequireResolve(pCtx);
	return NAVIGATE_SUCCESS;
}

static luarequire_NavigateResult LuaRequireToChild(lua_State *L, void *pCtxVoid, const char *pName)
{
	SLuaRequireContext *pCtx = static_cast<SLuaRequireContext *>(pCtxVoid);
	if(pCtx == nullptr || pName == nullptr || pName[0] == '\0' || str_comp(pName, ".config") == 0)
		return NAVIGATE_NOT_FOUND;

	if(!pCtx->m_ModulePath.empty())
		pCtx->m_ModulePath += '/';
	pCtx->m_ModulePath += pName;

	if(LuaRequireResolve(pCtx) == ELuaRequireResolution::NotFound)
		return NAVIGATE_NOT_FOUND;
	return NAVIGATE_SUCCESS;
}

static bool LuaRequireIsModulePresent(lua_State *L, void *pCtxVoid)
{
	const SLuaRequireContext *pCtx = static_cast<const SLuaRequireContext *>(pCtxVoid);
	return pCtx != nullptr && pCtx->m_ModulePresent;
}

static luarequire_WriteResult LuaRequireGetChunkName(lua_State *L, void *pCtxVoid, char *pBuffer, size_t BufferSize, size_t *pSizeOut)
{
	const SLuaRequireContext *pCtx = static_cast<const SLuaRequireContext *>(pCtxVoid);
	if(pCtx == nullptr)
		return WRITE_FAILURE;
	return LuaRequireWriteString("@" + pCtx->m_FilePath, pBuffer, BufferSize, pSizeOut);
}

static luarequire_WriteResult LuaRequireGetLoadName(lua_State *L, void *pCtxVoid, char *pBuffer, size_t BufferSize, size_t *pSizeOut)
{
	const SLuaRequireContext *pCtx = static_cast<const SLuaRequireContext *>(pCtxVoid);
	if(pCtx == nullptr)
		return WRITE_FAILURE;
	return LuaRequireWriteString(pCtx->m_FilePath, pBuffer, BufferSize, pSizeOut);
}

static luarequire_WriteResult LuaRequireGetCacheKey(lua_State *L, void *pCtxVoid, char *pBuffer, size_t BufferSize, size_t *pSizeOut)
{
	const SLuaRequireContext *pCtx = static_cast<const SLuaRequireContext *>(pCtxVoid);
	if(pCtx == nullptr)
		return WRITE_FAILURE;
	return LuaRequireWriteString(pCtx->m_FilePath, pBuffer, BufferSize, pSizeOut);
}

static luarequire_ConfigStatus LuaRequireGetConfigStatus(lua_State *L, void *pCtx)
{
	return CONFIG_ABSENT;
}

static luarequire_WriteResult LuaRequireGetConfig(lua_State *L, void *pCtx, char *pBuffer, size_t BufferSize, size_t *pSizeOut)
{
	return WRITE_FAILURE;
}

static int LuaRequireLoad(lua_State *L, void *pCtxVoid, const char *pPath, const char *pChunkName, const char *pLoadName)
{
	SLuaRequireContext *pCtx = static_cast<SLuaRequireContext *>(pCtxVoid);
	if(pCtx == nullptr || pCtx->m_pStorage == nullptr)
		luaL_error(L, "lua storage is not available");

	IOHANDLE ScriptFile = pCtx->m_pStorage->OpenFile(pLoadName, IOFLAG_READ, IStorage::TYPE_ALL);
	if(!ScriptFile)
		luaL_error(L, "could not read module '%s'", pLoadName);

	void *pFileData = nullptr;
	unsigned FileSize = 0;
	const bool Read = io_read_all(ScriptFile, &pFileData, &FileSize);
	io_close(ScriptFile);
	if(!Read)
		luaL_error(L, "could not read module '%s'", pLoadName);

	size_t BytecodeSize = 0;
	char *pBytecode = luau_compile(static_cast<const char *>(pFileData), FileSize, nullptr, &BytecodeSize);
	std::free(pFileData);
	if(pBytecode == nullptr)
		luaL_error(L, "could not compile module '%s'", pLoadName);

	int Status = luau_load(L, pChunkName, pBytecode, BytecodeSize, 0);
	std::free(pBytecode);
	if(Status != 0)
		lua_error(L);

	Status = lua_pcall(L, 0, LUA_MULTRET, 0);
	if(Status != 0)
		lua_error(L);

	return lua_gettop(L) - 4;
}

static void LuaRequireConfigInit(luarequire_Configuration *pConfig)
{
	if(pConfig == nullptr)
		return;

	pConfig->is_require_allowed = LuaRequireIsAllowed;
	pConfig->reset = LuaRequireReset;
	pConfig->jump_to_alias = LuaRequireJumpToAlias;
	pConfig->to_parent = LuaRequireToParent;
	pConfig->to_child = LuaRequireToChild;
	pConfig->is_module_present = LuaRequireIsModulePresent;
	pConfig->get_chunkname = LuaRequireGetChunkName;
	pConfig->get_loadname = LuaRequireGetLoadName;
	pConfig->get_cache_key = LuaRequireGetCacheKey;
	pConfig->get_config_status = LuaRequireGetConfigStatus;
	pConfig->get_config = LuaRequireGetConfig;
	pConfig->load = LuaRequireLoad;
}
#endif

CLua::CLua()
{
	CLua::ms_pStaticLua = this;
}

CLua::~CLua() = default;

void CLua::SetStaticVars(IServer *pServer, CGameContext *pGameServer)
{
	//	CLua::ms_pServer = pServer;
	//	CLua::ms_pCServer = (CServer *)pServer;
	//	CLua::ms_pGameServer = pGameServer;
	CLua::ms_pCGameServer = pGameServer;
}

void CLua::Init()
{
	m_pStorage = Kernel()->RequestInterface<IStorage>();
	m_pConsole = Kernel()->RequestInterface<IConsole>();
	m_pServer = Kernel()->RequestInterface<IServer>();
}

const char *CLua::GetError(int i)
{
	if(i < 0)
		i = ((int)m_lErrors.size() + i);
	if(i > (int)m_lErrors.size() - 1)
		return "< error while getting error: given index out of range >";
	return m_lErrors[i].c_str();
}

void CLua::ExecScriptFile(const char *pFileName)
{
	IOHANDLE ScriptFile = Storage()->OpenFile(pFileName, IOFLAG_READ, IStorage::TYPE_ALL);
	if(!ScriptFile)
	{
		dbg_msg("scripting", "unable to open '%s'", pFileName);
		return;
	}

	if(g_Config.m_Debug)
		dbg_msg("lua-script-loader", "loading script '%s'", pFileName);

	char aChunk[1024 * 64];
	int Bytes = io_read(ScriptFile, &aChunk, sizeof(aChunk));
	if(Bytes <= 0)
		return;

	aChunk[Bytes] = '\0';
	ExecScript(aChunk, pFileName);
}

// Load a script from lua/ through Luau's require cache. Runtime scripts are
// modules, so a file loaded here and later required by a map (or by another
// runtime module) is executed only once.
bool CLua::RequireScriptFile(const char *pFileName)
{
	if(g_Config.m_SvLua == 0)
		return false;

#if CONF_LUA
	lua_State *L = GetLuaState();
	if(L == nullptr)
	{
		dbg_msg("lua", "error: tried to require '%s' without lua state", pFileName);
		return false;
	}

	if(g_Config.m_Debug)
		dbg_msg("lua-script-loader", "requiring script '%s'", pFileName);

	std::string ModulePath = pFileName;
	if(ModulePath.rfind("lua/", 0) == 0)
		ModulePath.erase(0, 4);
	if(ModulePath.size() >= 5 && ModulePath.compare(ModulePath.size() - 5, 5, ".luau") == 0)
		ModulePath.resize(ModulePath.size() - 5);
	ModulePath = "./" + ModulePath;

	// require() resolves relative paths from the caller's chunk name.
	static const char sRequireScript[] = "return require(...)";
	size_t BytecodeSize = 0;
	char *pBytecode = luau_compile(sRequireScript, sizeof(sRequireScript) - 1, nullptr, &BytecodeSize);
	if(pBytecode == nullptr)
	{
		dbg_msg("lua", "error: unable to compile require helper");
		return false;
	}
	int Status = luau_load(L, "@lua/script.luau", pBytecode, BytecodeSize, 0);
	std::free(pBytecode);
	if(Status != 0)
	{
		LuaErrorFunc(L);
		return false;
	}

	lua_pushstring(L, ModulePath.c_str());
	Status = lua_pcall(L, 1, 1, 0);
	if(Status != 0)
	{
		LuaErrorFunc(L);
		return false;
	}

	lua_pop(L, 1);
	return true;
#else
	return false;
#endif
}

void CLua::ExecScript(const char *pScript, const char *pAsFileName)
{
	if(g_Config.m_SvLua == 0)
		return;

#if CONF_LUA
	if(GetLuaState() == nullptr)
	{
		dbg_msg("lua", "error: tried to exec a script without lua state");
		return;
	}
	if(!pAsFileName)
		pAsFileName = "lua/script.luau";
	const std::string ChunkName = std::string("@") + pAsFileName;

	size_t BytecodeSize = 0;
	char *pBytecode = luau_compile(pScript, str_length(pScript), nullptr, &BytecodeSize);
	if(pBytecode == nullptr)
	{
		dbg_msg("lua", "error: unable to compile script");
		return;
	}
	int Status = luau_load(GetLuaState(), ChunkName.c_str(), pBytecode, BytecodeSize, 0);
	std::free(pBytecode);
	if(Status != 0)
	{
		LuaErrorFunc(GetLuaState());
		return;
	}

	Status = lua_pcall(GetLuaState(), 0, 0, 0);

	if(Status != 0)
	{
		LuaErrorFunc(GetLuaState());
	}
#endif
}

void CLua::StartupLua()
{
#if CONF_LUA
	if(m_pLuaState)
		lua_close(m_pLuaState);

	m_pLuaState = luaL_newstate();

	lua_callbacks(m_pLuaState)->panic = &LuaPanic;
	lua_pushcfunction(m_pLuaState, LuaErrorFunc, "errorfunc");
	lua_setglobal(m_pLuaState, "errorfunc");

	luaL_openlibs(m_pLuaState);

	if(!m_pRequireContext)
		m_pRequireContext = std::make_unique<SLuaRequireContext>();
	m_pRequireContext->m_pStorage = Storage();
	m_pRequireContext->m_ModulePath.clear();
	m_pRequireContext->m_FilePath.clear();
	m_pRequireContext->m_ModulePresent = false;
	luaopen_require(m_pLuaState, LuaRequireConfigInit, m_pRequireContext.get());

	dbg_msg("lua", "started");

	RegisterLuaBindings();
#endif
}

bool CLua::LoadScript(const char *pPath)
{
	if(g_Config.m_SvLua == 0)
		return false;

#if CONF_LUA
	if(GetLuaState() == nullptr)
	{
		dbg_msg("lua", "error: tried to load '%s' without lua state", pPath);
		return false;
	}

	if(g_Config.m_Debug)
		dbg_msg("lua-script-loader", "loading script '%s'", pPath);

	IOHANDLE ScriptFile = Storage()->OpenFile(pPath, IOFLAG_READ, IStorage::TYPE_ALL);
	if(!ScriptFile)
	{
		dbg_msg("scripting", "unable to open '%s'", pPath);
		return false;
	}

	void *pFileData = nullptr;
	unsigned FileSize = 0;
	if(!io_read_all(ScriptFile, &pFileData, &FileSize))
	{
		io_close(ScriptFile);
		dbg_msg("scripting", "unable to read '%s'", pPath);
		return false;
	}
	io_close(ScriptFile);

	size_t BytecodeSize = 0;
	char *pBytecode = luau_compile(static_cast<const char *>(pFileData), FileSize, nullptr, &BytecodeSize);
	std::free(pFileData);
	if(pBytecode == nullptr)
	{
		dbg_msg("lua", "unable to compile '%s'", pPath);
		return false;
	}
	const std::string ChunkName = std::string("@") + pPath;
	int Status = luau_load(GetLuaState(), ChunkName.c_str(), pBytecode, BytecodeSize, 0);
	std::free(pBytecode);
	if(Status != 0)
	{
		LuaErrorFunc(GetLuaState());
		return false;
	}

	Status = lua_pcall(GetLuaState(), 0, 0, 0);

	if(Status != 0)
	{
		LuaErrorFunc(GetLuaState());
		return false;
	}

	return true;
#else
	return false;
#endif
}

bool CLua::HasGlobalCallable(const char *pName)
{
	if(g_Config.m_SvLua == 0)
		return false;

#if CONF_LUA
	luabridge::LuaRef ref = luabridge::getGlobal(GetLuaState(), pName);
	return ref.isCallable();
#else
	return false;
#endif
}

/*
int CLua::LoadFolderHelper(const char *pFolder)
{
	dbg_msg("Lua", "Loading Folder '%s'", pFolder);
	CListdirLoadHelper *pParams = new CListdirLoadHelper;
	pParams->m_pSelf = this;

	m_pStorage->ListDirectoryVerbose(IStorage::TYPE_ALL, pFolder, ListdirLoadCallback, pParams);

	int result = pParams->m_NumFiles;
	delete pParams;
	return result;
}*/

int CLua::ListdirLoadCallback(const char *pName, const char *pFullPath, int is_dir, int dir_type, void *pUser)
{
	if(pName[0] == '.')
		return 0;
	if(!is_dir) // these should only be checked for files
	{
		if(str_length(pName) < 6)
		{
			if(g_Config.m_Debug)
				dbg_msg("lua-loader", "skipping '%s' for too short filename", pName);
			return 0;
		}
		if(str_comp_nocase(&pName[str_length(pName) - 5], ".luau") != 0)
		{
			if(g_Config.m_Debug)
				dbg_msg("lua-loader", "skipping '%s' for not ending with '.luau'", pName);
			return 0;
		}
	}

	CListdirLoadHelper *pHelper = (CListdirLoadHelper *)pUser;

	CLua *pSelf = pHelper->m_pSelf;

	// char aFullPath[1024];
	// str_format(aFullPath, sizeof(aFullPath), "%s/%s", pHelper->m_pFullPath, pName);

	if(g_Config.m_Debug)
		dbg_msg("lua", "CLua::ListdirTestCallback(%s, %i, %i, %p) -> %i: %s", pName, is_dir, dir_type, pUser, pHelper->m_NumFiles, pFullPath);
	if(is_dir)
	{
		//		pHelper->m_NumFiles += pSelf->LoadFolderHelper(pFullPath);
		// pSelf->m_pStorage->ListDirectoryVerbose(IStorage::TYPE_ALL, pFullPath, ListdirLoadCallback, pUser);
	}
	else
	{
		if(!pSelf->LoadScript(pFullPath))
		{
			dbg_msg("lua", "failed to load '%s'", pFullPath);
		}
		else
		{
			pHelper->m_NumFiles += 1;

			if(g_Config.m_Debug)
				dbg_msg("lua", "loaded '%s'", pFullPath);
		}
	}

	return 0;
}

int CLua::ListdirTestCallback(const char *pName, int is_dir, int dir_type, void *pUser)
{
	if(pName[0] == '.')
		return 0;

	CListdirTestHelper *pHelper = (CListdirTestHelper *)pUser;

	if(g_Config.m_Debug)
		dbg_msg("lua", "(searching '%s') CLua::ListdirTestCallback(%s, %i, %i, %p)", pHelper->m_pSearch, pName, is_dir, dir_type, pUser);
	if(is_dir && str_comp(pName, pHelper->m_pSearch) == 0)
	{
		pHelper->m_Found = true;
		return 1;
	}

	return 0;
}

int CLua::HandleException(std::exception &e)
{
	return HandleException(e.what());
}

int CLua::HandleException(const char *pError)
{
	dbg_msg("lua", "ERROR: %s", pError);

	CLua::ms_pStaticLua->m_lErrors.emplace_back(pError);

	// todo something more versatile

	return 0;
}

ILua *CreateLua() { return new CLua; }
