-- Host-provided globals and API types for the Lua scripts.
-- Keep this in sync with lua_apidef.cpp and ic_lua.cpp.

declare extern type Vec2 with
    x: number
    y: number
    function Length(self): number
    function Normalized(self): Vec2
    function __add(self, other: Vec2): Vec2
    function __sub(self, other: Vec2): Vec2
    function __mul(self, factor: number): Vec2
    function __div(self, factor: number): Vec2
    function __eq(self, other: Vec2): boolean
end

declare extern type ArrayVec2 with
    function Size(self): number
    function At(self, index: number): Vec2
end

declare extern type PlayersNumber with
    Humans: number
    Infected: number
    Spectators: number
end

--- Constructor: `CClientMask(number)` or `CClientMask(string)`
---
--- Example: `CClientMask(0)` creates a CClientMask with all bits set to false
declare extern type CClientMask with
    --- Set all bits to true
    function SetAll(self)
    --- Set all bits to false
    function UnsetAll(self)
    --- Set the bit at position `pos` to the value `value`
    function Set(self, pos: number, value: boolean)
    function At(self, pos: number): boolean
    function Size(self): number
end

declare extern type CPlayer with
    Team: number
    CID: number
    PlayerFlags: number
    SpectatorID: number
    RespawnTick: number
    DieTick: number
    function Respawn(self)
    --- team: Consts.Team
    --- do_chat_msg: default true
    function SetTeam(self, team: number, do_chat_msg: boolean?)
    --- weapon: Consts.KillWeapon
    function KillCharacter(self, weapon: number)
    function IsBot(self): boolean
end

declare extern type CIcPlayer extends CPlayer with
    Class: string
    MaxHP: number
    Tag: string
    Score: number
    Deaths: number
    function HookProtectionEnabled(self): boolean
    --- automatic: default true
    function SetHookProtection(self, value: boolean, automatic: boolean?)
    function SpecialCameraIsActive(self): boolean
    function ResetSpecialCamera(self)
    function GetSpecialCameraTargetCid(self): number
    function SetSpecialCameraTargetCid(self, client_id: number, duration: number)
end

declare extern type CBaseBotPlayer extends CIcPlayer with
    Lives: number
    MaxLives: number
    RespawnInterval: number
    LastSeenTargetAtTick: number?
    function UpdateControls(self)
end

declare extern type CHiveMind with
end

declare extern type CIcEntity with
    Position: Vec2
    Velocity: Vec2
    Lifespan: number
    ProximityRadius: number
    function MoveTo(self, position: Vec2)
    function Destroy(self)
    function MarkForDestroy(self)
end

declare extern type CPlacedObject extends CIcEntity with
    SecondPosition: Vec2
    MaxLength: number
    function HasSecondPosition(self): boolean
end

declare extern type CControlPoint extends CPlacedObject with
    function IsTaken(self): boolean
    function IsInfected(self): boolean
    function SetNextEffectTime(self, seconds: number)
end

declare extern type CDoor extends CPlacedObject with
    function SetOpen(self, open: boolean)
end

declare extern type CScientistMine extends CPlacedObject with
    function SetExplosionRadius(self, tiles: number)
end

declare extern type CTurret extends CPlacedObject with
    ReloadDuration: number
    Damage: number
    Destructable: boolean
end

declare extern type CCharacter with
    CID: number
    Position: Vec2
    Health: number
    Armor: number
    MaxArmor: number
    TeleCheckpoint: number
    function GetPosition(self): Vec2
    function SetPosition(self, position: Vec2)
    function Move(self, relative_position: Vec2)
    function ResetVelocity(self)
    function SetVelocity(self, new_velocity: Vec2)
    function AddVelocity(self, addition: Vec2)
    function GetHealthArmorSum(self): number
    function SetHealthArmor(self, health_amount: number, armor_amount: number)
    function AddAmmo(self, weapon: number, ammo: number)
    function GetAmmo(self, weapon: number): number
    --- ammo: default -1
    function GiveWeapon(self, weapon: number, ammo: number?)
    function TakeAllWeapons(self)
    function IncreaseOverallHp(self, amount: number): boolean
    function SetEmote(self, emote: number, tick: number)
    function IsAlive(self): boolean
    function TeleportToTeleId(self, tele_number: number, tele_type: number)
end

declare extern type CIcCharacter extends CCharacter with
    FreezeStartTick: number
    function IsInfected(self): boolean
    function Heal(self, hit_points: number, from: number?): boolean
    --- from: Give the armor on behalf of player 'from' (use -1 as 'no player')
    function GiveArmor(self, amount: number, from: number?)
    --- from: Give the health on behalf of player 'from' (use -1 as 'no player')
    function GiveHealth(self, amount: number, from: number?)
    function GetDropLevel(self): number
    function SetDropLevel(self, level: number)
    function IsPassenger(self): boolean
    function HasPassenger(self): boolean
    function GetPassenger(self): CIcCharacter
    function GetTaxi(self): CIcCharacter
    --- Driver is the last Taxi in a chain
    function GetTaxiDriver(self): CIcCharacter
    function IsInvisible(self): boolean
    function MakeVisible(self)
    function GrantInvisibility(self, duration: number)
    function SetInvincible(self, invincible: number)
    function SetDeepDefence(self, active: boolean)
    function IsSleeping(self): boolean
    --- duration: Sleep duration in seconds
    --- from: Put to sleep on behalf of player 'from' (use -1 as 'no player')
    function PutToSleep(self, duration: number, from: number)
    function CancelSleep(self)
    function AwakenedBy(self): number
    --- duration: The effect duration in seconds
    --- from: Make blind on behalf of player 'from' (use -1 as 'no player')
    function MakeBlind(self, duration: number, from: number)
    function ResetBlindness(self)
    function IsBlind(self): boolean
    function IsFrozen(self): boolean
    function Unfreeze(self)
    --- from: Try to unfreeze on behalf of player 'from' (use -1 as 'no player')
    function TryUnfreeze(self, from: number)
    function IsInSlowMotion(self): boolean
    function MakeSlow(self, duration: number, from: number?): number
    function IsPoisoned(self): boolean
    function ResetPoisonEffect(self)
    function LoveEffect(self, time: number)
    function IsInLove(self): boolean
    function ResetLoveEffect(self)
    function IsDead(self): boolean
    function SetDeadForDuration(self, duration: number)
    function SetAntiFireDuration(self, seconds: number)
end

declare extern type IServer with
    --- The current tick
    Tick: number
    --- The number of ticks per second
    TickSpeed: number
    --- Returns Consts.AuthLevel
    function GetAuthedState(self, client_id: number): number
    function Kick(self, client_id: number, reason: string)
    function GetClientName(self, client_id: number): string
end

declare extern type CCollision with
    Width: number
    Height: number
    function CheckPoint(self, pos: Vec2): boolean
end

declare extern type CGameServer with
    Collision: CCollision
    --- Whether the game is paused
    Paused: boolean
    --- index: The vote index (starts with 0)
    --- text: The vote description text
    --- command: The vote command to execute on voted yes
    function InsertVote(self, index: number, text: string, command: string)
    --- text: The vote description text
    --- command: The vote command to execute on voted yes
    function AddVote(self, text: string, command: string)
    --- vote: The vote description or command
    function RemoveVote(self, vote: string)
    function ClearVotes(self)
    --- text: The vote description text
    --- command: The vote command to execute on voted yes
    --- reason: The vote reasons
    function StartVote(self, text: string, command: string, reason: string)
    function EndVote(self)
    function CreateDamageInd(self, pos: Vec2, angle_mod: number, amount: number, mask: CClientMask?)
    --- weapon: Consts.KillWeapon
    function CreateExplosion(self, pos: Vec2, owner: number, weapon: number, mask: CClientMask?)
    function CreateHammerHit(self, pos: Vec2, mask: CClientMask?)
    function CreatePlayerSpawn(self, pos: Vec2, mask: CClientMask?)
    function CreateDeath(self, pos: Vec2, who: number, mask: CClientMask?)
    --- sound: Consts.Sound
    function CreateSound(self, pos: Vec2, sound: number, mask: CClientMask?)
    --- sound: Consts.Sound
    --- target: default -1
    function CreateSoundGlobal(self, sound: number, target: number?)
    --- targetId: client id
    --- text: The vote description text
    function SendChatTarget(self, targetId: number, text: string)
    --- team: Consts.Team
    --- spam_protection_client_id: default -1
    function SendChat(self, client_id: number, team: number, text: string, spam_protection_client_id: number?)
    --- emoticon: Consts.Emoticon
    function SendEmoticon(self, client_id: number, emoticon: number)
    --- priority: Consts.BroadcastPriority
    function SendBroadcast(self, to: number, text: string, priority: number, lifespan: number)
end

declare extern type MapInfo with
    MinimumPlayers: number
    MaximumPlayers: number
    Enabled: boolean
    Name: string
end

declare extern type IGameController with
    RaceEnabled: boolean
    HealthArmorHudEnabled: boolean
    AmmoHudEnabled: boolean
    function IsGameOver(self): boolean
end

declare extern type CIcGameController extends IGameController with
    --- The server gametype
    GameType: string
    --- The type of the round
    RoundType: string
    RoundStartTick: number
    InfectionTick: number
    InfectionStartTick: number
    RoundTick: number
    TimeLimitSeconds: number
    InfectionDelaySeconds: number
    WinCheckEnabled: boolean
    VotesEnabled: boolean
    RoundMinimumPlayers: number
    RoundMinimumInfected: number
    function AddMapInfo(self, map_name: string): MapInfo
    function GetMapInfo(self, map_name: string): MapInfo
    function GetPlayer(self, player_id: number): CIcPlayer?
    function GetCharacter(self, player_id: number): CIcCharacter?
    function GetSecondsAfterInfection(self): number
    function GetSecondsElapsed(self): number
    function GetSecondsRemaining(self): number
    --- include_bots: default false
    function GetPlayersNumber(self, include_bots: boolean?): PlayersNumber
    function GetHeroFlagPositions(self): ArrayVec2
    function GetHumanSpawns(self): ArrayVec2
    function GetInfectedSpawns(self): ArrayVec2
    function SetHumanSpawnEnabled(self, index: number, enabled: boolean)
    function SetInfectedSpawnEnabled(self, index: number, enabled: boolean)
    function IsPositionAvailableForHumans(self, flag_position: Vec2): boolean
    function UpdateHeroFlags(self)
    function StartRound(self)
    function FinishRound(self)
    function CancelRound(self)
    --- round_type: The type of the round
    function QueueRound(self, round_type: string)
    --- seconds: Starts a warmup for the given number of seconds
    function DoWarmup(self, seconds: number)
    function PrepareSurvival(self)
    function GetPlayerClassEnabled(self, class_name: string): boolean
    function SetPlayerClassEnabled(self, class_name: string, enabled: boolean): boolean
    function ResetPlayerClassEnabled(self, class_name: string): boolean
    function ResetPlayerClassesEnablement(self)
    function AddControlPoint(self, at: Vec2): CControlPoint
    function AddDoor(self, from: Vec2, to: Vec2): CDoor
    function AddSciMine(self): CScientistMine
    function AddLaserWall(self): CPlacedObject
    function AddLooperWall(self): CPlacedObject
    function AddTurret(self): CTurret
    function AddBot(self, class_name: string): CBaseBotPlayer
    function GetBot(self, client_id: number): CBaseBotPlayer?
    function RemoveBot(self, client_id: number): boolean
    function RemoveAllBots(self)
    function SurvivalGetGameConfiguration(self): SurvivalGameConfiguration
    --- wave: The wave number (starts with 1)
    --- wave_name: The wave name (title)
    function SurvivalAddWave(self, wave: number, wave_name: string)
    --- wave: The wave number (starts with 1)
    --- class_name: The bot class name
    function SurvivalAddBot(self, wave: number, class_name: string): SurvivalBotConfiguration
end

declare extern type TweaksArray with
    function Add(self, tweak_name: string)
    function Remove(self, tweak_name: string)
    function Contains(self, tweak_name: string): boolean
    function At(self, index: number): string
    function Size(self): number
end

declare extern type SurvivalBotConfiguration with
    --- The class name
    Class: string
    Tag: string
    --- Spawn second
    SpawnSecond: number
    --- Spawn point ID
    SpawnPointId: number
    --- Spawn witch ID
    SpawnWitchId: number
    --- Makes the game using lua Get_character_spawn_position() if set
    ScriptedSpawn: boolean
    --- Lives
    Lives: number
    --- MaxHP
    HP: number
    --- Drop level
    DropLevel: number
    --- Respawn interval in seconds
    RespawnInterval: number
    function GetTweaks(self): TweaksArray
end

declare extern type SurvivalGameConfiguration with
    Hardmode: boolean
    function Reset(self)
end

declare extern type Game with
    Server: IServer
    Context: CGameServer
    Controller: CIcGameController
end

declare vec2: (number?, number?) -> Vec2
declare Game: Game
declare debug_messages_target: number?
