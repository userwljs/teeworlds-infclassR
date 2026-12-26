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

declare extern type CClientMask with
    function SetAll(self)
    function UnsetAll(self)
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
    function SetTeam(self, team: number, do_chat_msg: boolean?)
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
    function GiveArmor(self, amount: number, from: number)
    function GiveHealth(self, amount: number, from: number)
    function GetDropLevel(self): number
    function SetDropLevel(self, level: number)
    function IsPassenger(self): boolean
    function HasPassenger(self): boolean
    function GetPassenger(self): CIcCharacter
    function GetTaxi(self): CIcCharacter
    function GetTaxiDriver(self): CIcCharacter
    function IsInvisible(self): boolean
    function MakeVisible(self)
    function GrantInvisibility(self, duration: number)
    function SetInvincible(self, invincible: number)
    function SetDeepDefence(self, active: boolean)
    function IsSleeping(self): boolean
    function PutToSleep(self, duration: number, from: number)
    function CancelSleep(self)
    function AwakenedBy(self): number
    function MakeBlind(self, duration: number, from: number)
    function ResetBlindness(self)
    function IsBlind(self): boolean
    function IsFrozen(self): boolean
    function Unfreeze(self)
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
    Tick: number
    TickSpeed: number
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
    Paused: boolean
    function InsertVote(self, index: number, text: string, command: string)
    function AddVote(self, text: string, command: string)
    function RemoveVote(self, vote: string)
    function ClearVotes(self)
    function StartVote(self, text: string, command: string, reason: string)
    function EndVote(self)
    function CreateDamageInd(self, pos: Vec2, angle_mod: number, amount: number, mask: CClientMask?)
    function CreateExplosion(self, pos: Vec2, owner: number, weapon: number, mask: CClientMask?)
    function CreateHammerHit(self, pos: Vec2, mask: CClientMask?)
    function CreatePlayerSpawn(self, pos: Vec2, mask: CClientMask?)
    function CreateDeath(self, pos: Vec2, who: number, mask: CClientMask?)
    function CreateSound(self, pos: Vec2, sound: number, mask: CClientMask?)
    function CreateSoundGlobal(self, sound: number, target: number?)
    function SendChatTarget(self, targetId: number, text: string)
    function SendChat(self, client_id: number, team: number, text: string, spam_protection_client_id: number?)
    function SendEmoticon(self, client_id: number, emoticon: number)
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
    GameType: string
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
    function QueueRound(self, round_type: string)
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
    function SurvivalAddWave(self, wave: number, wave_name: string)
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
    Class: string
    Tag: string
    SpawnSecond: number
    SpawnPointId: number
    SpawnWitchId: number
    ScriptedSpawn: boolean
    Lives: number
    HP: number
    DropLevel: number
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
