#import <Foundation/Foundation.h>
#import "GameOffsets.h"
#import "ESPPrefs.h"
#import "offsetmax.h"
#import "pid.h"

#include <string.h>

static NSString *const kSelectedGameIdKey = @"SelectedGameId";
static NSString *const kGameIdFF = @"ff";
static NSString *const kGameIdFFMax = @"ffmax";

// Free Fire VN 1.135.1  (dump: Free_Fire_VN_v1.135.1_Decrypted)
// Bảng cũ trong repo là FF TH 1.132.1 — khác build, đã thay toàn bộ.
// TypeInfo (script.json VN 1.135.1): COW.GameFacade_TypeInfo = 0xB9FB3C0,
//                                    COW.GameVarDef_TypeInfo = 0xB9FB470
// NOTE: field offsets often stay same across hotfixes; TypeInfo almost always moves.
static const GameOffsets kOffsetsFF = {
    // ============================================================
    // Free Fire VN 1.135.1 — dump: Free_Fire_VN_v1.135.1_Decrypted
    // (bản cũ trong repo là FF TH 1.132.1 — KHÁC build, đừng dùng lẫn)
    // OK   = đã đối chiếu dump.cs
    // KEEP = offset cấu trúc nội bộ (Unity / il2cpp / Dictionary) — không đổi
    // TODO = chưa xác định được, GIỮ NGUYÊN giá trị TH cũ, cần verify in-game
    // ============================================================
    .GameFacadeTypeInfo = 0xB9FB3C0, // OK VN1.135.1 — COW.GameFacade_TypeInfo
    .TypeInfoStatics = 0xB8, // OK VN1.135.1 — Il2CppClass.static_fields
    .CurrentGame = 0x0, // OK VN1.135.1 — GameFacade.CurrentGame
    .CurrentMatchGame = 0x8, // OK VN1.135.1 — GameFacade.CurrentMatchGame
    .Match = 0x90, // OK VN1.135.1 — MatchGame.m_Match
    .MatchLocalPlayer = 0xD8, // OK VN1.135.1 — Match local player (Player LNFBEPBFNDM)
    .MatchGameSceneLoaded = 0x148, // OK VN1.135.1 — MatchGame.m_SceneLoaded
    .CameraControllerManager = 0xE0, // OK VN1.135.1 — MatchGame.m_CameraControllerManager
    .MainCamera = 0x20, // OK VN1.135.1 — CameraControllerManager first Camera
    .CameraInner = 0x10, // KEEP VN1.135.1 — Unity native
    .ViewMatrixOff = 0x80, // KEEP VN1.135.1 — Unity native
    .ProjMatrixOff = 0xC0, // KEEP VN1.135.1 — Unity native
    .BodyPartTransNode = 0x10, // OK VN1.135.1 — ITransformNode inner
    .HeadNode = 0x720, // OK VN1.135.1 — node[1]
    .HipNode = 0x728, // OK VN1.135.1 — node[2]
    .LeftAnkleNode = 0x758, // OK VN1.135.1 — node[8]
    .RightAnkleNode = 0x760, // OK VN1.135.1 — node[9]
    .RightToeNode = 0x770, // OK VN1.135.1 — node[11]
    .LeftToeNode = 0x768, // OK VN1.135.1 — node[10]
    .LeftShoulderNode = 0x740, // OK VN1.135.1 — node[5]
    .RightShoulderNode = 0x748, // OK VN1.135.1 — node[6]
    .NeckNode = 0x730, // OK VN1.135.1 — node[3]
    .ChestNode = 0x738, // OK VN1.135.1 — node[4]
    .SpineNode = 0x750, // OK VN1.135.1 — node[7]
    .LeftHandNode = 0x7A0, // OK VN1.135.1 — node[17]
    .RightHandNode = 0x798, // OK VN1.135.1 — node[16]
    .LeftElbowNode = 0x7B0, // OK VN1.135.1 — node[19]
    .RightElbowNode = 0x7A8, // OK VN1.135.1 — node[18]
    .PlayerIDStruct = 0x480, // OK VN1.135.1 — Player.JDDGEGLJPPD HMGPJFPFGNN
    .PlayerID = 0x480, // OK VN1.135.1 — same
    .UserID = 0x470, // OK VN1.135.1 — Player.KOFIDKBHDBD ulong
    .IsClientBot = 0x518, // OK VN1.135.1 — Player.IsClientBot
    .IsDead = 0x7C, // OK VN1.135.1 — AttackableEntity.AEPALDBECFK
    .EntityRecycled = 0x28, // KEEP VN1.135.1 — GCommon.Entity.m_Recycle
    .EntityNeedUpdate = 0x20, // KEEP VN1.135.1 — GCommon.Entity.NeedUpdate
    .DataPool = 0x70, // OK VN1.135.1 — ReplicationEntity.m_PRIDataPool
    .DataPoolInner = 0x10, // KEEP VN1.135.1
    .DataPoolEntriesBase = 0x20, // KEEP VN1.135.1
    .DataPoolEntryStride = 0x8, // KEEP VN1.135.1
    .DataPoolValue = 0x18, // KEEP VN1.135.1
    .AimRotation = 0x68C, // OK VN1.135.1 — Quaternion <FABFBCAOJLP>
    .AimRotationAux = 0x6A8, // OK VN1.135.1 — Quaternion <OKOONBOMFOO>
    .CurrentAimRotation = 0x1C94, // OK VN1.135.1 — Player.m_CurrentAimRotation
    .CallSetAimRotationCount = 0x890, // OK VN1.135.1 — Player.CallSetAimRotationCount
    .UserControlHandler = 0x548, // OK VN1.135.1 — Player.CFGCFOJMDMO
    .AimSampleX = 0xA8, // OK VN1.135.1 — m_aimInputSampleX
    .AimSampleY = 0xB0, // OK VN1.135.1 — m_aimInputSampleY
    .AimSampleHead = 0xB8, // OK VN1.135.1 — m_aimInputSampleHead
    .AimSampleFilled = 0xBC, // OK VN1.135.1 — m_aimInputSampleFilled
    .AimSampleTickCounter = 0xC0, // OK VN1.135.1 — m_aimInputSampleTickCounter
    .AimAssistTypeInfo = 0xBB48080, // TODO chưa verify: CHƯA XÁC ĐỊNH — cần verify
    .AaStaticKnolgmjlcef = 0x24, // KEEP VN1.135.1
    .AaStaticNfkcllpalej = 0x28, // KEEP VN1.135.1
    .GameVarDefTypeInfo = 0xB9FB470, // OK VN1.135.1 — COW.GameVarDef_TypeInfo
    .GvdEnableCheckBuf = 0x48B4, // OK VN1.135.1 — GameVarDef.EnableCheckBuf
    .GvdEnableAimInputSample = 0x48B5, // OK VN1.135.1 — GameVarDef.EnableAimInputSample
    .GvdAimInputSampleCount = 0x48B8, // OK VN1.135.1 — GameVarDef.AimInputSampleCount
    .GvdAimInputSampleIntervalTick = 0x48BC, // OK VN1.135.1 — GameVarDef.AimInputSampleIntervalTick
    .GvdEnableInternalSetRotation = 0x104, // OK VN1.135.1 — GameVarDef.EnableInternalSetRotation
    .GvdRotationPlan = 0x3AE4, // OK VN1.135.1 — GameVarDef.RotationPlan
    .CheckBufPending = 0x624, // TODO chưa verify: bool sau AimRotation — cần verify
    .AimAssistPtr = 0x6B8, // OK VN1.135.1 — Player.m_AimAssist
    .AimAssistIceWallPtr = 0x6C0, // OK VN1.135.1 — Player.m_AimAssistForIceWall
    .EAimAssistMode = 0x6E0, // OK VN1.135.1 — Player.AEMKEONCNGA EAimAssist
    .PlayerAnimComponent = 0x7E0, // OK VN1.135.1 — NewPlayerAnimationSystemComponent
    .PlayerAttributes = 0x7E8, // OK VN1.135.1 — Player.PPDMHPONIEF
    .RunSpeedUpScale = 0x2C8, // OK VN1.135.1 — PlayerAttributes.RunSpeedUpScale
    .IsFiring = 0x1DF0, // TODO chưa verify: StartFireState enum — cần verify
    .IsPrepareAttack = 0x848, // TODO chưa verify: bool — candidate 0x8C8
    .LastFireBtnDownTime = 0x19EC, // OK VN1.135.1 — Player.LastFireBtnDownTime
    .LastPlayBulletTrackEffectTime = 0xF4C, // OK VN1.135.1 — Player.LastPlayBulletTrackEffectTime
    .LastSmartFireTime = 0xEB0, // OK VN1.135.1 — Player.LastSmartFireTime
    .VisibleObj = 0xAD0, // TODO chưa verify: BitArrayBoolean — candidate 0xB68/0xB78
    .VisibleObjFlags = 0x10, // KEEP VN1.135.1
    .ISVisibleCamera = 0x1, // KEEP VN1.135.1
    .ISVisibleDynamicPVS = 0x100000, // KEEP VN1.135.1
    .ISVisibleFPPMask = 0xFFFBFFFF, // KEEP VN1.135.1
    .MainCameraTransform = 0x460, // OK VN1.135.1 — Player.MainCameraTransform
    .MyPhysXData = 0x1D48, // TODO chưa verify: cần verify
    .PhxNpeononogeo = 0x20, // KEEP VN1.135.1
    .GhgState = 0x10, // KEEP VN1.135.1
    .Knocked = 0x13C8, // OK VN1.135.1 — Player.IsKnockedDownBleed
    .BeingRescuredState = 0x1CA2, // TODO chưa verify: cần verify
    .MatchPlayerDict = 0x128, // OK VN1.135.1 — Match.DEPGPMJOCKH Dictionary<PlayerID,Player>
    .DictEntries = 0x18, // KEEP VN1.135.1
    .DictCount = 0x20, // KEEP VN1.135.1
    .Il2CppArrayMaxLength = 0x18, // KEEP VN1.135.1
    .Il2CppArrayItems = 0x20, // KEEP VN1.135.1
    .DictEntryStrideBytePlayer = 0x28, // KEEP VN1.135.1
    .DictEntryValueOffByte = 0x20, // KEEP VN1.135.1
    .TransformInner = 0x10, // KEEP VN1.135.1
    .TransformMatrix = 0x38, // KEEP VN1.135.1
    .TransformIndex = 0x40, // KEEP VN1.135.1
    .MatrixList = 0x18, // KEEP VN1.135.1
    .MatrixIndices = 0x20, // KEEP VN1.135.1
    .Nickname = 0x508, // OK VN1.135.1 — Player.ELAEOPJOCGD string
    .StringFirstChar = 0x14, // KEEP VN1.135.1
    .ActiveWeapon = 0x678, // OK VN1.135.1 — Player.ActiveUISightingWeapon
    .WeaponID = 0x678, // OK VN1.135.1
    .WeaponCategory = 0xC4, // KEEP VN1.135.1
    .WeaponHolder = 0x740, // TODO chưa verify: cần verify (inv mgr)
    .HolderActiveWeapon = 0xA0, // KEEP VN1.135.1
    .WeaponRepItem = 0x608, // OK VN1.135.1 — LLKBKJNHFAO → UGCWeaponRepItem
    .SwitchWeaponTime = 0x294, // OK VN1.135.1 — UGCWeaponRepItem.<SwitchWeaponTime>
    .PreSwitchWeaponTime = 0x298, // OK VN1.135.1 — <PreSwitchWeaponTime>
    .PostSwitchWeaponTime = 0x29C, // OK VN1.135.1 — <PostSwitchWeaponTime>
    .NicknameDisplay = 0x510, // OK VN1.135.1 — Player.OriginalNickName
    .HitObjectInfo = 0xE50, // TODO chưa verify: CGKJLKPMGDJ — cần verify
    .HitObjectInfoAlt = 0xE58, // TODO chưa verify: cần verify
    .HitObjectDir = 0x40, // KEEP VN1.135.1
    .HitObjectOrigin = 0x4C, // KEEP VN1.135.1
    .FollowCameraObj = 0x710, // OK VN1.135.1 — Player.NPIGAIENJIN FollowCamera
    .FollowCameraDistance = 0x70, // KEEP VN1.135.1
    .VehicleIAmIn = 0x9B8, // OK VN1.135.1 — Player.GBAOHOKAIGP Vehicle
    .LevelStropIAmOn = 0x9D0, // OK VN1.135.1 — Player.MKKLFDLCPLL LevelStrop
    .RootNode = 0x718, // OK VN1.135.1 — node[0] of bone block
    .PlayerTransform = 0x780, // OK VN1.135.1 — Transform (index 13)
    .LastAimingTargetFromWeapon = 0xE68, // TODO chưa verify: cần verify
    .BaseGameUIScene = 0x10, // KEEP VN1.135.1
    .UIInGameScenePrepareCtrl = 0x780, // OK VN1.135.1 — UIInGameScene.m_PrepareCtrl
    .UIInGameSceneQuickUseMedkit = 0xAA8, // OK VN1.135.1 — UIInGameScene.m_UIHudQuickUseMedkitController
    .PrepTimerStartTime = 0xB8, // OK VN1.135.1 — UIHudPreparationTimerController.m_StartTime
    .PrepTimerTotalTime = 0xBC, // OK VN1.135.1 — m_TotalTime
    .PrepTimerContextType = 0xC0, // OK VN1.135.1 — m_ContextType
    .PrepTimerStage1Time = 0xC4, // OK VN1.135.1 — m_Stage1Time
    .PrepTimerIsFinished = 0x130, // OK VN1.135.1 — m_IsPrepareFinished
    .PrepTimerProgressSpeed = 0x150, // OK VN1.135.1 — m_CurrentProgressSpeed
    .PrepTimerProgressRate = 0x154, // OK VN1.135.1 — m_CurrentProgressRate
    .PlayerPrepTimerType = 0x53C, // OK VN1.135.1 — Player.BLDEBJAKPDA EPreparationTimerType
    .PlayerNetPrepDuration = 0x2970, // OK VN1.135.1 — PlayerNetwork.PEHHEHKAJGG
    .PlayerNetPrepType = 0x2974, // OK VN1.135.1 — PlayerNetwork.KDBMOIFICMD
    .PlayerNetPrepFloatA = 0x2984, // OK VN1.135.1 — NNEPMOOMOCD
    .PlayerNetPrepFloatB = 0x2988, // OK VN1.135.1 — MGJEEOHPMIO
    .PlayerIsCuring = 0x4F0, // TODO chưa verify: cần verify
    .PlayerIsPreparing = 0x4F9, // TODO chưa verify: 
    .PlayerIsEating = 0x4FA, // TODO chưa verify: 
    .PlayerIsRepairing = 0x4FB, // TODO chưa verify: 
    .PlayerNetPrepFloatC = 0x298C, // OK VN1.135.1 — MIPAAAJMPGG
    .PlayerNetPrepFloatD = 0x2538, // TODO chưa verify: cần verify
    .WeaponConsumableCsv = 0x68, // KEEP VN1.135.1
    .WeaponConsumableCsvFloatA = 0x24, // KEEP VN1.135.1
    .WeaponConsumableCsvFloatB = 0x28, // KEEP VN1.135.1
    .WeaponConsumableCsvFloatC = 0x40, // KEEP VN1.135.1
    .WeaponRepairRepItem = 0x78, // KEEP VN1.135.1
    .WeaponFirstAidRepItem = 0x80, // KEEP VN1.135.1
    .WeaponInhalerRepItem = 0x88, // KEEP VN1.135.1
    .UGCFirstAidDuration = 0x34, // KEEP VN1.135.1
    .UGCFirstAidPretime = 0x38, // KEEP VN1.135.1
    .UGCRepairPreTime = 0x20, // KEEP VN1.135.1
    .RepFireInterval = 0x208, // OK VN1.135.1 — UGCWeaponRepItem.<FireInterval>
    .RepRepeatFireInterval = 0x230, // OK VN1.135.1 — <RepeatFireInterval>
    .RepScatterNum = 0x224, // OK VN1.135.1 — <ScatterNum>
    .RepScatterMax = 0x228, // OK VN1.135.1 — <ScatterMax>
    .RepScatterSpeed = 0x270, // OK VN1.135.1 — <ScatterSpeed>
    .RepScatterRecoverSpeed = 0x274, // OK VN1.135.1 — <ScatterRecoverSpeed>
    .RepScatterMove = 0x27C, // OK VN1.135.1 — <ScatterMove>
    .AttrsBuffWeaponScatterScale = 0x118, // OK VN1.135.1 — PlayerAttributes.BuffWeaponScatterScale
    .AttrsBuffEcaWeaponScatterScale = 0x120, // OK VN1.135.1 — BuffEcaWeaponScatterScale
    .AttrsBuffEcaIgnoreWeaponScatter = 0x358, // OK VN1.135.1 — BuffEcaIgnoreWeaponScatter
    .AttrsReloadNoConsumeAmmo = 0x110, // OK VN1.135.1 — ReloadNoConsumeAmmoclip
    .AttrsShootNoReload = 0x111, // OK VN1.135.1 — ShootNoReload
    .AttrsFireIntervalScale = 0x258, // KEEP VN1.135.1 — cần verify (ARM64)
    .AttrsFireIntervalScaleTwo = 0x268, // KEEP VN1.135.1 — cần verify
    .AttrsFireIntervalScaleBuffECA = 0x270, // OK VN1.135.1 — FireIntervalScaleBuffECA_AccumulateWithBounds
    .ScaleAccumA = 0x18, // KEEP VN1.135.1
    .ScaleAccumB = 0x1C, // KEEP VN1.135.1
    .ScaleAccumC = 0x20, // KEEP VN1.135.1
    .ScaleAccumD = 0x24, // KEEP VN1.135.1
    .ScaleAccumE = 0x28, // KEEP VN1.135.1
    .SafeRefHashSet = 0x10, // KEEP VN1.135.1
    .HashSetBuckets = 0x10, // KEEP VN1.135.1
    .HashSetSlots = 0x18, // KEEP VN1.135.1
    .HashSetCount = 0x20, // KEEP VN1.135.1
    .HashSetLastIndex = 0x24, // KEEP VN1.135.1
    .HashSetFreeList = 0x28, // KEEP VN1.135.1
    .FppGameModeEnable = 0x9F9, // OK VN1.135.1 — GameModeSetting.FPPGameModeEnable
    .FppRecoil = 0xA40, // OK VN1.135.1 — GameModeSetting.FPPRecoil
    .FppVibrateRotate = 0xA41, // OK VN1.135.1 — FPPVibrateRotate
    .FppVibrateRotateSpeed = 0xA44, // OK VN1.135.1 — FPPVibrateRotateSpeed
    .FppRecoilYCycleTime = 0xA50, // OK VN1.135.1 — FPPRecoilYCycleTime
    .FppRecoilZCycleTime = 0xA54, // OK VN1.135.1 — FPPRecoilZCycleTime
    .FppRecoilYFactor = 0xA58, // OK VN1.135.1 — FPPRecoilYFactor
    .FppRecoilZFactor = 0xA5C, // OK VN1.135.1 — FPPRecoilZFactor
    .FppRecoilBackwardX = 0xA60, // OK VN1.135.1 — FPPRecoilBackwardX
    .FppRecoilBackwardZ = 0xA64, // OK VN1.135.1 — FPPRecoilBackwardZ
    .FppRecoilBackwardSpeed = 0xA68, // OK VN1.135.1 — FPPRecoilBackwardSpeed
    .FppCameraMaxfireRotateAngle = 0xA84, // OK VN1.135.1 — FPPCameraMaxfireRotateAngle
    .FppCameraFireRotateTime = 0xA88, // OK VN1.135.1 — FPPCameraFireRotateTime
    .RuntimeWeapon = 0x17E8, // TODO chưa verify: cần verify
};

// Free Fire MAX — values from offsetmax.h (clone of FF until user patches)
static const GameOffsets kOffsetsFFMax = {
    .GameFacadeTypeInfo = MAX_kGameFacadeTypeInfo,
    .TypeInfoStatics = MAX_kTypeInfoStatics,
    .CurrentGame = MAX_kCurrentGame,
    .CurrentMatchGame = MAX_kCurrentMatchGame,
    .Match = MAX_kMatch,
    .MatchLocalPlayer = MAX_kMatchLocalPlayer,
    .MatchGameSceneLoaded = MAX_kMatchGameSceneLoaded,
    .CameraControllerManager = MAX_kCameraControllerManager,
    .MainCamera = MAX_kMainCamera,
    .CameraInner = MAX_kCameraInner,
    .ViewMatrixOff = MAX_kViewMatrixOff,
    .ProjMatrixOff = MAX_kProjMatrixOff,
    .BodyPartTransNode = MAX_kBodyPartTransNode,
    .HeadNode = MAX_kHeadNode,
    .HipNode = MAX_kHipNode,
    .LeftAnkleNode = MAX_kLeftAnkleNode,
    .RightAnkleNode = MAX_kRightAnkleNode,
    .RightToeNode = MAX_kRightToeNode,
    .LeftToeNode = MAX_kLeftToeNode,
    .LeftShoulderNode = MAX_kLeftShoulderNode,
    .RightShoulderNode = MAX_kRightShoulderNode,
    .NeckNode = MAX_kNeckNode,
    .ChestNode = MAX_kChestNode,
    .SpineNode = MAX_kSpineNode,
    .LeftHandNode = MAX_kLeftHandNode,
    .RightHandNode = MAX_kRightHandNode,
    .LeftElbowNode = MAX_kLeftElbowNode,
    .RightElbowNode = MAX_kRightElbowNode,
    .PlayerIDStruct = MAX_kPlayerIDStruct,
    .PlayerID = MAX_kPlayerID,
    .UserID = MAX_kUserID,
    .IsClientBot = MAX_kIsClientBot,
    .IsDead = MAX_kIsDead,
    .EntityRecycled = MAX_kEntityRecycled,
    .EntityNeedUpdate = MAX_kEntityNeedUpdate,
    .DataPool = MAX_kDataPool,
    .DataPoolInner = MAX_kDataPoolInner,
    .DataPoolEntriesBase = MAX_kDataPoolEntriesBase,
    .DataPoolEntryStride = MAX_kDataPoolEntryStride,
    .DataPoolValue = MAX_kDataPoolValue,
    .AimRotation = MAX_kAimRotation,
    .AimRotationAux = MAX_kAimRotationAux,
    .CurrentAimRotation = MAX_kCurrentAimRotation,
    .CallSetAimRotationCount = MAX_kCallSetAimRotationCount,
    .UserControlHandler = MAX_kUserControlHandler, // TH 0x4D0 + 8 = 0x4D8
    .AimSampleX = 0xA0, // UserControlHandler object layout — same as TH
    .AimSampleY = 0xA8,
    .AimSampleHead = 0xB0,
    .AimSampleFilled = 0xB4,
    .AimSampleTickCounter = 0xB8,
    .AimAssistTypeInfo = MAX_kAimAssistTypeInfo,
    .AaStaticKnolgmjlcef = MAX_kAaStaticKnolgmjlcef,
    .AaStaticNfkcllpalej = MAX_kAaStaticNfkcllpalej,
    .GameVarDefTypeInfo = MAX_kGameVarDefTypeInfo,
    .GvdEnableCheckBuf = MAX_kGvdEnableCheckBuf,
    .GvdEnableAimInputSample = MAX_kGvdEnableAimInputSample,
    .GvdAimInputSampleCount = MAX_kGvdAimInputSampleCount,
    .GvdAimInputSampleIntervalTick = MAX_kGvdAimInputSampleIntervalTick,
    .GvdEnableInternalSetRotation = MAX_kGvdEnableInternalSetRotation,
    .GvdRotationPlan = MAX_kGvdRotationPlan,
    .CheckBufPending = 0x62C, // TH 0x624 + MAX mid-field +8 (AimRot 0x61c→0x624 bool, Aux 0x630)
    .AimAssistPtr = MAX_kAimAssistPtr,
    .AimAssistIceWallPtr = MAX_kAimAssistIceWallPtr,
    .EAimAssistMode = MAX_kEAimAssistMode,
    .PlayerAnimComponent = MAX_kPlayerAnimComponent,
    .PlayerAttributes = MAX_kPlayerAttributes,
    .RunSpeedUpScale = MAX_kRunSpeedUpScale,
    .IsFiring = MAX_kIsFiring,
    .IsPrepareAttack = MAX_kIsPrepareAttack,
    .LastFireBtnDownTime = MAX_kLastFireBtnDownTime,
    .LastPlayBulletTrackEffectTime = MAX_kLastPlayBulletTrackEffectTime,
    .LastSmartFireTime = MAX_kLastSmartFireTime,
    .VisibleObj = MAX_kVisibleObj,
    .VisibleObjFlags = MAX_kVisibleObjFlags,
    .ISVisibleCamera = MAX_kISVisibleCamera,
    .ISVisibleDynamicPVS = MAX_kISVisibleDynamicPVS,
    .ISVisibleFPPMask = MAX_kISVisibleFPPMask,
    .MainCameraTransform = MAX_kMainCameraTransform,
    .MyPhysXData = MAX_kMyPhysXData,
    .PhxNpeononogeo = MAX_kPhxNpeononogeo,
    .GhgState = MAX_kGhgState,
    .Knocked = MAX_kKnocked,
    .BeingRescuredState = MAX_kBeingRescuredState,
    .MatchPlayerDict = MAX_kMatchPlayerDict,
    .DictEntries = MAX_kDictEntries,
    .DictCount = MAX_kDictCount,
    .Il2CppArrayMaxLength = MAX_kIl2CppArrayMaxLength,
    .Il2CppArrayItems = MAX_kIl2CppArrayItems,
    .DictEntryStrideBytePlayer = MAX_kDictEntryStrideBytePlayer,
    .DictEntryValueOffByte = MAX_kDictEntryValueOffByte,
    .TransformInner = MAX_kTransformInner,
    .TransformMatrix = MAX_kTransformMatrix,
    .TransformIndex = MAX_kTransformIndex,
    .MatrixList = MAX_kMatrixList,
    .MatrixIndices = MAX_kMatrixIndices,
    .Nickname = MAX_kNickname,
    .StringFirstChar = MAX_kStringFirstChar,
    .ActiveWeapon = MAX_kActiveWeapon,
    .WeaponID = MAX_kWeaponID,
    .WeaponCategory = MAX_kWeaponCategory,
    .WeaponHolder = MAX_kWeaponHolder,
    .HolderActiveWeapon = MAX_kHolderActiveWeapon,
    .WeaponRepItem = MAX_kWeaponRepItem,
    .SwitchWeaponTime = MAX_kSwitchWeaponTime,
    .PreSwitchWeaponTime = MAX_kPreSwitchWeaponTime,
    .PostSwitchWeaponTime = MAX_kPostSwitchWeaponTime,
    .NicknameDisplay = MAX_kNicknameDisplay,
    .HitObjectInfo = MAX_kHitObjectInfo,
    .HitObjectInfoAlt = MAX_kHitObjectInfoAlt,
    .HitObjectDir = MAX_kHitObjectDir,
    .HitObjectOrigin = MAX_kHitObjectOrigin,
    .FollowCameraObj = MAX_kFollowCameraObj,
    .FollowCameraDistance = MAX_kFollowCameraDistance,
    .VehicleIAmIn = MAX_kVehicleIAmIn,
    .LevelStropIAmOn = MAX_kLevelStropIAmOn,
    .RootNode = MAX_kRootNode,
    .PlayerTransform = MAX_kPlayerTransform,
    .LastAimingTargetFromWeapon = MAX_kLastAimingTargetFromWeapon,
    .BaseGameUIScene = MAX_kBaseGameUIScene,
    .UIInGameScenePrepareCtrl = MAX_kUIInGameScenePrepareCtrl,
    .UIInGameSceneQuickUseMedkit = MAX_kUIInGameSceneQuickUseMedkit,
    .PrepTimerStartTime = MAX_kPrepTimerStartTime,
    .PrepTimerTotalTime = MAX_kPrepTimerTotalTime,
    .PrepTimerContextType = MAX_kPrepTimerContextType,
    .PrepTimerStage1Time = MAX_kPrepTimerStage1Time,
    .PrepTimerIsFinished = MAX_kPrepTimerIsFinished,
    .PrepTimerProgressSpeed = MAX_kPrepTimerProgressSpeed,
    .PrepTimerProgressRate = MAX_kPrepTimerProgressRate,
    .PlayerPrepTimerType = MAX_kPlayerPrepTimerType,
    .PlayerNetPrepDuration = MAX_kPlayerNetPrepDuration,
    .PlayerNetPrepType = MAX_kPlayerNetPrepType,
    .PlayerNetPrepFloatA = MAX_kPlayerNetPrepFloatA,
    .PlayerNetPrepFloatB = MAX_kPlayerNetPrepFloatB,
    .PlayerIsCuring = MAX_kPlayerIsCuring,
    .PlayerIsPreparing = MAX_kPlayerIsPreparing,
    .PlayerIsEating = MAX_kPlayerIsEating,
    .PlayerIsRepairing = MAX_kPlayerIsRepairing,
    .PlayerNetPrepFloatC = MAX_kPlayerNetPrepFloatC,
    .PlayerNetPrepFloatD = MAX_kPlayerNetPrepFloatD,
    .WeaponConsumableCsv = MAX_kWeaponConsumableCsv,
    .WeaponConsumableCsvFloatA = MAX_kWeaponConsumableCsvFloatA,
    .WeaponConsumableCsvFloatB = MAX_kWeaponConsumableCsvFloatB,
    .WeaponConsumableCsvFloatC = MAX_kWeaponConsumableCsvFloatC,
    .WeaponRepairRepItem = MAX_kWeaponRepairRepItem,
    .WeaponFirstAidRepItem = MAX_kWeaponFirstAidRepItem,
    .WeaponInhalerRepItem = MAX_kWeaponInhalerRepItem,
    .UGCFirstAidDuration = MAX_kUGCFirstAidDuration,
    .UGCFirstAidPretime = MAX_kUGCFirstAidPretime,
    .UGCRepairPreTime = MAX_kUGCRepairPreTime,
    .RepFireInterval = MAX_kRepFireInterval,
    .RepRepeatFireInterval = MAX_kRepRepeatFireInterval,
    .RepScatterNum = MAX_kRepScatterNum,
    .RepScatterMax = MAX_kRepScatterMax,
    .RepScatterSpeed = MAX_kRepScatterSpeed,
    .RepScatterRecoverSpeed = MAX_kRepScatterRecoverSpeed,
    .RepScatterMove = MAX_kRepScatterMove,
    .AttrsBuffWeaponScatterScale = MAX_kAttrsBuffWeaponScatterScale,
    .AttrsBuffEcaWeaponScatterScale = MAX_kAttrsBuffEcaWeaponScatterScale,
    .AttrsBuffEcaIgnoreWeaponScatter = MAX_kAttrsBuffEcaIgnoreWeaponScatter,
    .AttrsReloadNoConsumeAmmo = MAX_kAttrsReloadNoConsumeAmmo,
    .AttrsShootNoReload = MAX_kAttrsShootNoReload,
    .AttrsFireIntervalScale = MAX_kAttrsFireIntervalScale,
    .AttrsFireIntervalScaleTwo = MAX_kAttrsFireIntervalScaleTwo,
    .AttrsFireIntervalScaleBuffECA = MAX_kAttrsFireIntervalScaleBuffECA,
    .ScaleAccumA = MAX_kScaleAccumA,
    .ScaleAccumB = MAX_kScaleAccumB,
    .ScaleAccumC = MAX_kScaleAccumC,
    .ScaleAccumD = MAX_kScaleAccumD,
    .ScaleAccumE = MAX_kScaleAccumE,
    .SafeRefHashSet = MAX_kSafeRefHashSet,
    .HashSetBuckets = MAX_kHashSetBuckets,
    .HashSetSlots = MAX_kHashSetSlots,
    .HashSetCount = MAX_kHashSetCount,
    .HashSetLastIndex = MAX_kHashSetLastIndex,
    .HashSetFreeList = MAX_kHashSetFreeList,
    .FppGameModeEnable = MAX_kFppGameModeEnable,
    .FppRecoil = MAX_kFppRecoil,
    .FppVibrateRotate = MAX_kFppVibrateRotate,
    .FppVibrateRotateSpeed = MAX_kFppVibrateRotateSpeed,
    .FppRecoilYCycleTime = MAX_kFppRecoilYCycleTime,
    .FppRecoilZCycleTime = MAX_kFppRecoilZCycleTime,
    .FppRecoilYFactor = MAX_kFppRecoilYFactor,
    .FppRecoilZFactor = MAX_kFppRecoilZFactor,
    .FppRecoilBackwardX = MAX_kFppRecoilBackwardX,
    .FppRecoilBackwardZ = MAX_kFppRecoilBackwardZ,
    .FppRecoilBackwardSpeed = MAX_kFppRecoilBackwardSpeed,
    .FppCameraMaxfireRotateAngle = MAX_kFppCameraMaxfireRotateAngle,
    .FppCameraFireRotateTime = MAX_kFppCameraFireRotateTime,
    .RuntimeWeapon = MAX_kRuntimeWeapon,
};

static const GameOffsets *gActiveOffsets = &kOffsetsFF;
static bool gIsMax = false;

static bool GameIdIsMax(NSString *gameId) {
    if (![gameId isKindOfClass:[NSString class]]) return false;
    NSString *normalized = gameId.lowercaseString;
    return [normalized isEqualToString:kGameIdFFMax] ||
           [normalized isEqualToString:@"max"] ||
           [normalized isEqualToString:@"freefiremax"];
}

NSString *GameTargetSelectedId(void) {
    id raw = AppSettingsObjectForKey(kSelectedGameIdKey);
    if ([raw isKindOfClass:[NSString class]] && [(NSString *)raw length] > 0) {
        return GameIdIsMax((NSString *)raw) ? kGameIdFFMax : kGameIdFF;
    }
    return kGameIdFF;
}

void GameTargetSetSelectedId(NSString *gameId) {
    NSString *resolved = GameIdIsMax(gameId) ? kGameIdFFMax : kGameIdFF;
    AppSettingsSetObject(kSelectedGameIdKey, resolved);
    GameOffsetsReload();
}

void GameOffsetsReload(void) {
    gIsMax = GameIdIsMax(GameTargetSelectedId());
    gActiveOffsets = gIsMax ? &kOffsetsFFMax : &kOffsetsFF;
}

const GameOffsets *GameOffsetsCurrent(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        GameOffsetsReload();
    });
    if (!gActiveOffsets) {
        gActiveOffsets = &kOffsetsFF;
    }
    return gActiveOffsets;
}

bool GameTargetIsMax(void) {
    (void)GameOffsetsCurrent();
    return gIsMax;
}

const char *GameTargetProcessName(void) {
    return GameTargetIsMax() ? "FreeFireMAX" : "FreeFire";
}

// Jailed IPA path: kernel-rw provider instead of task_for_pid.
// DSMemory handles attach + module base + reads, all through kexploit.
#import "../DSMemory.h"
#import "pid.h"

int GameTargetProcessPid(void) {
    if (ds_attached()) {
        pid_t p = ds_pid();
        if (p > 0) return p;
    }
    const char *pName = GameTargetProcessName();
    pid_t sysctlPid = GetGameProcesspidExact(pName);
    if (sysctlPid > 0) {
        static pid_t s_lastLogPid = -1;
        if (sysctlPid != s_lastLogPid) {
            s_lastLogPid = sysctlPid;
            NSLog(@"[GameOffsets] Game '%s' detected via sysctl: PID=%d", pName, sysctlPid);
        }
    }
    return sysctlPid;
}

bool GameTargetIsRunning(void) {
    if (ds_attached()) return true;
    return (GameTargetProcessPid() > 0);
}

uintptr_t GameTargetModuleBase(void) {
    if (!ds_attached()) {
        NSLog(@"[GameOffsets] GameTargetModuleBase: Attaching to '%s' via ds_attach()...", GameTargetProcessName());
        int ret = ds_attach();
        if (ret != 0) {
            static int s_failCount = 0;
            if (++s_failCount % 30 == 1) {
                NSLog(@"[GameOffsets] ds_attach() failed: code %d", ret);
            }
            return 0;
        }
        NSLog(@"[GameOffsets] ds_attach() SUCCESS: PID=%d, base=0x%llx", ds_pid(), ds_base());
    }
    return (uintptr_t)ds_base();
}
