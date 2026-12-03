// DarkSword - engine glue (iOS)
#pragma once
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface DSDrawEntity : NSObject
@property(nonatomic) CGRect box;
@property(nonatomic) float hp;
@property(nonatomic) BOOL dead;
@property(nonatomic) BOOL isTarget;
@property(nonatomic) float distance;
@property(nonatomic, copy) NSString *name;
@property(nonatomic) CGPoint headPoint;
@property(nonatomic) CGPoint footPoint;
@end

@interface DSGameEngine : NSObject
+ (instancetype)shared;

// config
- (void)loadConfigFromDisk;
- (void)saveConfigToDisk;
- (BOOL)attached;
- (BOOL)attach;
- (NSString *)statusText;
- (NSString *)configPath;

// vong lap - goi tu CADisplayLink
- (void)tickWithDelta:(float)dt screenSize:(CGSize)size;

// ket qua
@property(nonatomic, readonly) NSArray<DSDrawEntity *> *drawables;
@property(nonatomic, readonly) BOOL hasAim;
@property(nonatomic, readonly) CGPoint aimScreen;
@property(nonatomic, readonly) float aimDeltaYaw;
@property(nonatomic, readonly) float aimDeltaPitch;

// toggle tu menu
@property(nonatomic) BOOL espEnabled;
@property(nonatomic) BOOL aimEnabled;
@property(nonatomic) BOOL showLine;
@property(nonatomic) BOOL showName;
@property(nonatomic) BOOL showHp;
@property(nonatomic) BOOL showDistance;
@property(nonatomic) BOOL skipDead;
@property(nonatomic) BOOL teamCheck;
@property(nonatomic) int localTeam;
@property(nonatomic) float aimFov;
@property(nonatomic) float aimSmooth;
@property(nonatomic) float aimMaxDist;
@property(nonatomic) float aimPrediction;
@property(nonatomic) BOOL silentAim;
@end

NS_ASSUME_NONNULL_END
