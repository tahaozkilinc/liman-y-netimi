// Zamanli yerel bildirimler (iOS). Oyun ile dosya uzerinden konusur, bkz. src/bildirimler.gd:
//   bildirim_izin_iste    oyun yazar, izin penceresi acilir
//   bildirim_plan.json    oyun arka plana gecerken yazar, bildirimler kurulur
//   bildirim_durum.txt    burada yazilir: var, red, yok
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>

@interface LimanBildirim : NSObject
@end

@implementation LimanBildirim

static NSString *yol(NSString *ad) {
	NSString *b = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
	return [b stringByAppendingPathComponent:ad];
}

static dispatch_source_t izleyici;

+ (void)durumYaz {
	[UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *a) {
		NSString *d = a.authorizationStatus == UNAuthorizationStatusNotDetermined ? @"yok" : (a.authorizationStatus == UNAuthorizationStatusDenied ? @"red" : @"var");
		NSString *eski = [NSString stringWithContentsOfFile:yol(@"bildirim_durum.txt") encoding:NSUTF8StringEncoding error:nil];
		if (![d isEqualToString:eski]) {
			[d writeToFile:yol(@"bildirim_durum.txt") atomically:YES encoding:NSUTF8StringEncoding error:nil];
		}
	}];
}

+ (void)izinBak {
	NSFileManager *f = NSFileManager.defaultManager;
	if (![f fileExistsAtPath:yol(@"bildirim_izin_iste")]) {
		return;
	}
	[f removeItemAtPath:yol(@"bildirim_izin_iste") error:nil];
	[UNUserNotificationCenter.currentNotificationCenter
			requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound
						  completionHandler:^(BOOL tamam, NSError *hata) {
							  [LimanBildirim durumYaz];
						  }];
}

+ (void)planla {
	NSData *v = [NSData dataWithContentsOfFile:yol(@"bildirim_plan.json")];
	id d = v ? [NSJSONSerialization JSONObjectWithData:v options:0 error:nil] : nil;
	if (![d isKindOfClass:NSDictionary.class]) {
		return;
	}
	UNUserNotificationCenter *m = UNUserNotificationCenter.currentNotificationCenter;
	[m removeAllPendingNotificationRequests];
	int no = 0;
	for (NSDictionary *q in d[@"liste"]) {
		UNMutableNotificationContent *i = [UNMutableNotificationContent new];
		i.title = d[@"baslik"];
		i.body = q[@"metin"];
		i.sound = UNNotificationSound.defaultSound;
		UNTimeIntervalNotificationTrigger *t = [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:MAX(1.0, [q[@"sn"] doubleValue]) repeats:NO];
		NSString *ad = [NSString stringWithFormat:@"liman_%d", no++];
		[m addNotificationRequest:[UNNotificationRequest requestWithIdentifier:ad content:i trigger:t] withCompletionHandler:nil];
	}
	[NSFileManager.defaultManager removeItemAtPath:yol(@"bildirim_plan.json") error:nil];
}

+ (void)load {
	NSNotificationCenter *n = NSNotificationCenter.defaultCenter;
	[n addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *_) {
		// plani oyun yazar; kisa bir arka plan suresi icinde beklenir
		UIApplication *u = UIApplication.sharedApplication;
		__block UIBackgroundTaskIdentifier is = [u beginBackgroundTaskWithExpirationHandler:^{
			[u endBackgroundTask:is];
			is = UIBackgroundTaskInvalid;
		}];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
			if (u.applicationState == UIApplicationStateBackground) {
				[LimanBildirim planla];
			}
			if (is != UIBackgroundTaskInvalid) {
				[u endBackgroundTask:is];
				is = UIBackgroundTaskInvalid;
			}
		});
	}];
	[n addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *_) {
		UNUserNotificationCenter *m = UNUserNotificationCenter.currentNotificationCenter;
		[m removeAllPendingNotificationRequests];
		[m removeAllDeliveredNotifications];
		[LimanBildirim durumYaz];
		if (!izleyici) {
			int fd = open(yol(@"").fileSystemRepresentation, O_EVTONLY);
			if (fd >= 0) {
				izleyici = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE, dispatch_get_main_queue());
				dispatch_source_set_event_handler(izleyici, ^{
					[LimanBildirim izinBak];
				});
				dispatch_resume(izleyici);
			}
		}
		[LimanBildirim izinBak];
	}];
}

@end
