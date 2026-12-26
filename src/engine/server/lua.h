#ifndef ENGINE_SERVER_LUA_H
#define ENGINE_SERVER_LUA_H

#include <exception>
#include <memory>
#include <string>
#include <vector>

#include <engine/lua.h>

class CGameContext;
class CServer;
class IConsole;
class IServer;
class IStorage;

struct lua_State;
struct SLuaRequireContext;

class CLua : public ILua
{
	IStorage *m_pStorage = nullptr;
	IConsole *m_pConsole = nullptr;

	static CLua *ms_pStaticLua;

public:
	//	static IServer *ms_pServer;
	//	static CServer *ms_pCServer;
	//	static IGameServer *ms_pGameServer;
	static CGameContext *ms_pCGameServer;

private:
	std::vector<std::string> m_lErrors;

protected:
	class IStorage *Storage() { return m_pStorage; }
	class IConsole *Console() { return m_pConsole; }

public:
	CLua();
	~CLua() override;

	void Init() override;
	void StartupLua() override;
	const char *GetError(int i) override;
	int NumErrors() const override { return m_lErrors.size(); }

	void ExecScriptFile(const char *pFileName) override;
	bool RequireScriptFile(const char *pFileName) override;
	void ExecScript(const char *pScript, const char *pAsFileName = nullptr) override;

	bool LoadScript(const char *pPath);

	bool HasGlobalCallable(const char *pName) override;

	static int ListdirLoadCallback(const char *pName, const char *pFullPath, int is_dir, int dir_type, void *pUser);
	static int ListdirTestCallback(const char *pName, int is_dir, int dir_type, void *pUser);

	static void SetStaticVars(IServer *pServer, CGameContext *pGameServer);

	static int HandleException(std::exception &e);
	static int HandleException(const char *pError);

	static IServer *m_pServer;

private:
	//	int LoadFolderHelper(const char *pFolder);

	void RegisterLuaBindings();
	std::unique_ptr<SLuaRequireContext> m_pRequireContext;

	// helper stuff
	struct CListdirLoadHelper
	{
		CLua *m_pSelf{};
		unsigned m_NumFiles{};
	};

	struct CListdirTestHelper
	{
		const char *m_pSearch{};
		bool m_Found{};
	};
};

#endif
