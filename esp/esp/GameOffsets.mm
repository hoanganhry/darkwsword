#import <Foundation/Foundation.h>
#import "GameOffsets.h"
#import "ESPPrefs.h"
#import "offsetmax.h"
#import "pid.h"

#include <string.h>

static NSString *const kSelectedGameIdKey = @"SelectedGameId";
static NSString *const kGameIdFF = @"ff";
static NSString *const kGameIdFFMax = @"ffmax";

// Free Fire VN — remapped from dump.cs (2026-12 build).
// Bones/aim/weapon/attribute offsets shifted; see tools/OFFSETS_VN.txt for the diff.
// TypeInfo RVAs (GameFacade / AimAssist / GameVarDef) are NOT in dump.cs — still 1.132.1 values,
// refresh them from script.json (Il2CppDumper) or by scanning module base.
static const GameOffsets kOffsetsFF = {
    .GameFacadeTypeInfo = 0xBB46A50, // kept 1.132.1 (unverified in VN dump)
    .TypeInfoStatics = 0xB8, // Il2CppClass.static_fields
    .CurrentGame = 0x0, // VN dump: GameFacade.CurrentGame
    .CurrentMatchGame = 0x8, // VN dump: GameFacade.CurrentMatchGame
    .Match = 0x90, // VN dump: MatchGame.m_Match
    .MatchLocalPlayer = 0xD8, // VN dump: Match.LocalPlayer
    .MatchGameSceneLoaded = 0x148, // VN dump: MatchGame.m_SceneLoaded
    .CameraControllerManager = 0xE0, // VN dump: MatchGame.m_CameraControllerManager
    .MainCamera = 0x20, // VN dump: CameraControllerManager.<Camera> @0x20 (unchanged)
    .CameraInner = 0x10, // native Camera inner — unchanged until tested
    .ViewMatrixOff = 0x80, // native view matrix — unchanged until tested
    .ProjMatrixOff = 0xC0, // native proj matrix — unchanged until tested
    .BodyPartTransNode = 0x10, // il2cpp object header — unchanged
    .HeadNode = 0x720, // VN dump: Player ITransformNode bone block (+0x80)
    .HipNode = 0x728, // VN dump: Player ITransformNode bone block (+0x80)
    .LeftAnkleNode = 0x758, // VN dump: Player ITransformNode bone block (+0x80)
    .RightAnkleNode = 0x760, // VN dump: Player ITransformNode bone block (+0x80)
    .RightToeNode = 0x770, // VN dump: Player ITransformNode bone block (+0x80)
    .LeftToeNode = 0x768, // VN dump: Player ITransformNode bone block (+0x80)
    .LeftShoulderNode = 0x740, // VN dump: Player ITransformNode bone block (+0x80)
    .RightShoulderNode = 0x748, // VN dump: Player ITransformNode bone block (+0x80)
    .NeckNode = 0x730, // VN dump: Player ITransformNode bone block (+0x80)
    .ChestNode = 0x738, // VN dump: Player ITransformNode bone block (+0x80)
    .SpineNode = 0x750, // VN dump: Player ITransformNode bone block (+0x80)
    .LeftHandNode = 0x7a0, // VN dump: Player ITransformNode bone block (+0x80)
    .RightHandNode = 0x798, // VN dump: Player ITransformNode bone block (+0x80)
    .LeftElbowNode = 0x7b0, // VN dump: Player ITransformNode bone block (+0x80)
    .RightElbowNode = 0x7a8, // VN dump: Player ITransformNode bone block (+0x80)
    .PlayerIDStruct = 0x480, // VN dump: Player.<PlayerID>k__BackingField (HMGPJFPFGNN)
    .PlayerID = 0x480, // VN dump: Player <PlayerID> != 0x408
    .UserID = 0x470, // VN dump: Player ulong uid
    .IsClientBot = 0x518, // VN dump: Player.IsClientBot
    .IsDead = 0x7C, // VN dump: AttackableEntity (0x7C bool) — unchanged
    .EntityRecycled = 0x28, // VN dump: GCommon.Entity.m_Recycle
    .EntityNeedUpdate = 0x20, // VN dump: GCommon.Entity.NeedUpdate
    .DataPool = 0x70, // VN dump: ReplicationEntity.m_PRIDataPool (0x70) — unchanged
    .DataPoolInner = 0x10, // VN dump: ReplicationDataPoolUnsafe.m_Datas (0x10)
    .DataPoolEntriesBase = 0x20, // il2cpp array data start
    .DataPoolEntryStride = 0x8, // array of object refs
    .DataPoolValue = 0x18, // ReplicationDataUnsafe.Value (0x18)
    .AimRotation = 0x68C, // VN dump: Player.<FABFBCAOJLP>k__BackingField Quaternion
    .AimRotationAux = 0x6A8, // VN dump: Player.<OKOONBOMFOO>k__BackingField Quaternion
    .CurrentAimRotation = 0x1C94, // VN dump: Player.m_CurrentAimRotation Quaternion
    .CallSetAimRotationCount = 0x890, // VN dump: Player.CallSetAimRotationCount
    .UserControlHandler = 0x548, // VN dump: Player.CFGCFOJMDMO : UserControlHandler
    .AimSampleX = 0xA8, // VN dump: UserControlHandler.m_aimInputSampleX
    .AimSampleY = 0xB0, // VN dump: m_aimInputSampleY
    .AimSampleHead = 0xB8, // VN dump: m_aimInputSampleHead
    .AimSampleFilled = 0xBC, // VN dump: m_aimInputSampleFilled
    .AimSampleTickCounter = 0xC0, // VN dump: m_aimInputSampleTickCounter
    .AimAssistTypeInfo = 0xBB48080, // kept 1.132.1 (unverified in VN dump)
    .AaStaticKnolgmjlcef = 0x24, // kept 1.132.1 (unverified in VN dump)
    .AaStaticNfkcllpalej = 0x28, // kept 1.132.1 (unverified in VN dump)
    .GameVarDefTypeInfo = 0xBB46AF8, // kept 1.132.1 (unverified in VN dump)
    .GvdEnableCheckBuf = 0x48B4, // VN dump: GameVarDef.EnableCheckBuf
    .GvdEnableAimInputSample = 0x48B5, // VN dump: GameVarDef.EnableAimInputSample
    .GvdAimInputSampleCount = 0x48B8, // VN dump: GameVarDef.AimInputSampleCount
    .GvdAimInputSampleIntervalTick = 0x48BC, // VN dump: GameVarDef.AimInputSampleIntervalTick
    .GvdEnableInternalSetRotation = 0x104, // VN dump: GameVarDef.EnableInternalSetRotation
    .GvdRotationPlan = 0x3AE4, // VN dump: GameVarDef.RotationPlan
    .CheckBufPending = 0x6C8, // VN dump: Player.<OOMHCFJHOOJ>k__BackingField bool (VERIFY)
    .AimAssistPtr = 0x6B8, // VN dump: Player.m_AimAssist
    .AimAssistIceWallPtr = 0x6C0, // VN dump: Player.m_AimAssistForIceWall
    .EAimAssistMode = 0x6E0, // VN dump: Player.AEMKEONCNGA : EAimAssist
    .PlayerAnimComponent = 0x7E0, // VN dump: Player NewPlayerAnimationSystemComponent
    .PlayerAttributes = 0x7E8, // VN dump: Player.PPDMHPONIEF : PlayerAttributes
    .RunSpeedUpScale = 0x2C8, // VN dump: PlayerAttributes.RunSpeedUpScale
    .IsFiring = 0x2220, // VN dump: Player.KIEFNNHJJPN : StartFireState (EMKNPFMCLNB)
    .IsPrepareAttack = 0x8C8, // VN dump: Player bool k__BackingField (get_IsPrepareAttack) (VERIFY)
    .LastFireBtnDownTime = 0x19EC, // VN dump: Player.LastFireBtnDownTime
    .LastPlayBulletTrackEffectTime = 0xF4C, // VN dump: Player.LastPlayBulletTrackEffectTime
    .LastSmartFireTime = 0xEB0, // VN dump: Player.LastSmartFireTime
    .VisibleObj = 0xB68, // VN dump: Player BitArrayBoolean (VisMask)
    .VisibleObjFlags = 0x10, // VN dump: BitArray.m_Value @0x10
    .ISVisibleCamera = 0x1, // flag bit — unchanged
    .ISVisibleDynamicPVS = 0x100000, // flag bit — unchanged
    .ISVisibleFPPMask = 0xFFFBFFFF, // flag mask — unchanged
    .MainCameraTransform = 0x460, // VN dump: Player.MainCameraTransform (Transform)
    .MyPhysXData = 0x1D48, // kept 1.132.1 (unverified in VN dump)
    .PhxNpeononogeo = 0x20, // PhysX inner ptr (verify)
    .GhgState = 0x10, // PhysX state enum (verify)
    .Knocked = 0x13C8, // VN dump: Player.IsKnockedDownBleed
    .BeingRescuredState = 0x1CA2, // kept 1.132.1 (unverified in VN dump)
    .MatchPlayerDict = 0x128, // VN dump: Match.<Dictionary<PlayerID,Player>>
    .DictEntries = 0x18, // il2cpp Dictionary — unchanged
    .DictCount = 0x20, // il2cpp Dictionary._count
    .Il2CppArrayMaxLength = 0x18, // il2cpp array max_length
    .Il2CppArrayItems = 0x20, // il2cpp array items
    .DictEntryStrideBytePlayer = 0x28, // il2cpp Entry stride
    .DictEntryValueOffByte = 0x20, // il2cpp Entry value
    .TransformInner = 0x10, // UnityEngine.Transform native inner — unchanged
    .TransformMatrix = 0x38, // UnityEngine.Transform native
    .TransformIndex = 0x40, // UnityEngine.Transform native
    .MatrixList = 0x18, // UnityEngine.Transform native
    .MatrixIndices = 0x20, // UnityEngine.Transform native
    .Nickname = 0x508, // VN dump: Player string nickname
    .StringFirstChar = 0x14, // il2cpp String chars
    .ActiveWeapon = 0x678, // VN dump: Player.ActiveUISightingWeapon
    .WeaponID = 0x678, // VN dump: same as ActiveWeapon
    .WeaponCategory = 0xC4, // legacy, unused by ESP
    .WeaponHolder = 0x740, // legacy inventory path (new build has no InventoryMgr slot)
    .HolderActiveWeapon = 0xA0, // legacy inventory path
    .WeaponRepItem = 0x608, // VN dump: weapon(DLDJFMBHDPP) : UGCWeaponRepItem
    .SwitchWeaponTime = 0x294, // VN dump: UGCWeaponRepItem.<SwitchWeaponTime>
    .PreSwitchWeaponTime = 0x298, // VN dump: UGCWeaponRepItem.<PreSwitchWeaponTime>
    .PostSwitchWeaponTime = 0x29C, // VN dump: UGCWeaponRepItem.<PostSwitchWeaponTime>
    .NicknameDisplay = 0x510, // VN dump: Player.OriginalNickName
    .HitObjectInfo = 0xF18, // VN dump: Player.AHIECPJOJOL : JNHPMNJDKEN
    .HitObjectInfoAlt = 0xF20, // VN dump: Player.BDIDJEBPDHD : JNHPMNJDKEN
    .HitObjectDir = 0x40, // VN dump: JNHPMNJDKEN Vector3 @0x40
    .HitObjectOrigin = 0x4C, // VN dump: JNHPMNJDKEN Vector3 @0x4C
    .FollowCameraObj = 0x710, // VN dump: Player.NPIGAIENJIN : FollowCamera
    .FollowCameraDistance = 0x70, // FollowCamera float offset (verify on device)
    .VehicleIAmIn = 0x9B8, // VN dump: Player.GBAOHOKAIGP : Vehicle
    .LevelStropIAmOn = 0x9D0, // VN dump: Player.MKKLFDLCPLL : LevelStrop
    .RootNode = 0x718, // VN dump: Player first ITransformNode (block start)
    .PlayerTransform = 0x780, // VN dump: Player.DHAEKPLOBKB : Transform
    .LastAimingTargetFromWeapon = 0xF30, // VN dump: Player.<CIAJAPHKPFN>k__BackingField
    .BaseGameUIScene = 0x10, // VN dump: BaseGame.m_UIScene @0x10
    .UIInGameScenePrepareCtrl = 0x780, // VN dump: UIInGameScene.m_PrepareCtrl
    .UIInGameSceneQuickUseMedkit = 0xAA8, // VN dump: UIInGameScene.m_UIHudQuickUseMedkitController
    .PrepTimerStartTime = 0xB8, // VN dump: UIHudPreparationTimerController.m_StartTime
    .PrepTimerTotalTime = 0xBC, // VN dump: m_TotalTime
    .PrepTimerContextType = 0xC0, // VN dump: m_ContextType
    .PrepTimerStage1Time = 0xC4, // VN dump: m_Stage1Time
    .PrepTimerIsFinished = 0x130, // VN dump: m_IsPrepareFinished
    .PrepTimerProgressSpeed = 0x150, // VN dump: m_CurrentProgressSpeed
    .PrepTimerProgressRate = 0x154, // VN dump: m_CurrentProgressRate
    .PlayerPrepTimerType = 0x53C, // VN dump: Player.BLDEBJAKPDA : EPreparationTimerType
    .PlayerNetPrepDuration = 0x2970, // VN dump: PlayerNetwork float before prep type
    .PlayerNetPrepType = 0x2974, // VN dump: PlayerNetwork.KDBMOIFICMD : EPreparationTimerType
    .PlayerNetPrepFloatA = 0x2984, // VN dump: PlayerNetwork.NNEPMOOMOCD
    .PlayerNetPrepFloatB = 0x2988, // VN dump: PlayerNetwork.MGJEEOHPMIO
    .PlayerIsCuring = 0x568, // VN dump: Player bool
    .PlayerIsPreparing = 0x571, // VN dump: Player bool
    .PlayerIsEating = 0x572, // VN dump: Player bool
    .PlayerIsRepairing = 0x573, // VN dump: Player bool
    .PlayerNetPrepFloatC = 0x298C, // VN dump: PlayerNetwork.MIPAAAJMPGG
    .PlayerNetPrepFloatD = 0x29A0, // VN dump: PlayerNetwork.MPBPNMJLOEE
    .WeaponConsumableCsv = 0x68, // weapon cfg — verify
    .WeaponConsumableCsvFloatA = 0x24, // weapon cfg — verify
    .WeaponConsumableCsvFloatB = 0x28, // weapon cfg — verify
    .WeaponConsumableCsvFloatC = 0x40, // weapon cfg — verify
    .WeaponRepairRepItem = 0x78, // weapon cfg — verify
    .WeaponFirstAidRepItem = 0x80, // weapon cfg — verify
    .WeaponInhalerRepItem = 0x88, // weapon cfg — verify
    .UGCFirstAidDuration = 0x34, // VN dump: UGCFirstAidKitRepItem.<Duration>
    .UGCFirstAidPretime = 0x38, // VN dump: UGCFirstAidKitRepItem.<Pretime>
    .UGCRepairPreTime = 0x20, // VN dump: UGCRepairArmorKitRepItem.<PreTime>
    .RepFireInterval = 0x208, // VN dump: UGCWeaponRepItem.<FireInterval>
    .RepRepeatFireInterval = 0x230, // VN dump: UGCWeaponRepItem.<RepeatFireInterval>
    .RepScatterNum = 0x224, // VN dump: UGCWeaponRepItem.<ScatterNum>
    .RepScatterMax = 0x228, // VN dump: UGCWeaponRepItem.<ScatterMax>
    .RepScatterSpeed = 0x270, // VN dump: UGCWeaponRepItem.<ScatterSpeed>
    .RepScatterRecoverSpeed = 0x274, // VN dump: UGCWeaponRepItem.<ScatterRecoverSpeed>
    .RepScatterMove = 0x27C, // VN dump: UGCWeaponRepItem.<ScatterMove>
    .AttrsBuffWeaponScatterScale = 0x118, // VN dump: PlayerAttributes.BuffWeaponScatterScale
    .AttrsBuffEcaWeaponScatterScale = 0x120, // VN dump: PlayerAttributes.BuffEcaWeaponScatterScale
    .AttrsBuffEcaIgnoreWeaponScatter = 0x358, // VN dump: PlayerAttributes.BuffEcaIgnoreWeaponScatter
    .AttrsReloadNoConsumeAmmo = 0x110, // VN dump: PlayerAttributes.ReloadNoConsumeAmmoclip
    .AttrsShootNoReload = 0x111, // VN dump: PlayerAttributes.ShootNoReload
    .AttrsFireIntervalScale = 0x260, // VN dump: PlayerAttributes float (fire interval scale)
    .AttrsFireIntervalScaleTwo = 0x278, // VN dump: PlayerAttributes float
    .AttrsFireIntervalScaleBuffECA = 0x270, // VN dump: PlayerAttributes.FireIntervalScaleBuffECA_AccumulateWithBounds
    .ScaleAccumA = 0x18, // CDNOIECMFMP<T> iface field
    .ScaleAccumB = 0x1C, // CDNOIECMFMP<T> iface field
    .ScaleAccumC = 0x20, // CDNOIECMFMP<T> iface field
    .ScaleAccumD = 0x24, // CDNOIECMFMP<T> iface field
    .ScaleAccumE = 0x28, // CDNOIECMFMP<T> iface field
    .SafeRefHashSet = 0x10, // SafeReference.m_References
    .HashSetBuckets = 0x10, // System.Collections.Generic.HashSet._buckets
    .HashSetSlots = 0x18, // HashSet._slots
    .HashSetCount = 0x20, // HashSet._count
    .HashSetLastIndex = 0x24, // HashSet._lastIndex
    .HashSetFreeList = 0x28, // HashSet._freeList
    .FppGameModeEnable = 0x9F9, // VN dump: GameModeSetting.FPPGameModeEnable
    .FppRecoil = 0xA40, // VN dump: GameModeSetting.FPPRecoil
    .FppVibrateRotate = 0xA41, // VN dump: GameModeSetting.FPPVibrateRotate
    .FppVibrateRotateSpeed = 0xA44, // VN dump: GameModeSetting.FPPVibrateRotateSpeed
    .FppRecoilYCycleTime = 0xA50, // VN dump: GameModeSetting.FPPRecoilYCycleTime
    .FppRecoilZCycleTime = 0xA54, // VN dump: GameModeSetting.FPPRecoilZCycleTime
    .FppRecoilYFactor = 0xA58, // VN dump: GameModeSetting.FPPRecoilYFactor
    .FppRecoilZFactor = 0xA5C, // VN dump: GameModeSetting.FPPRecoilZFactor
    .FppRecoilBackwardX = 0xA60, // VN dump: GameModeSetting.FPPRecoilBackwardX
    .FppRecoilBackwardZ = 0xA64, // VN dump: GameModeSetting.FPPRecoilBackwardZ
    .FppRecoilBackwardSpeed = 0xA68, // VN dump: GameModeSetting.FPPRecoilBackwardSpeed
    .FppCameraMaxfireRotateAngle = 0xA84, // VN dump: GameModeSetting.FPPCameraMaxfireRotateAngle
    .FppCameraFireRotateTime = 0xA88, // VN dump: GameModeSetting.FPPCameraFireRotateTime
    .RuntimeWeapon = 0x1970, // VN dump: Player.CEMHJOIHAHH : weapon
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
