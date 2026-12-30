// Zamanli yerel bildirimler (iOS). Oyun ile dosya uzerinden konusur, bkz. src/bildirimler.gd:
//   bildirim_izin_iste    oyun yazar, izin penceresi acilir
//   bildirim_plan.json    oyun arka plana gecerken yazar, bildirimler kurulur
//   bildirim_durum.txt    burada yazilir: var, red, yok
#import <UIKit/UIKit.h>
#import <MetricKit/MetricKit.h>
#import <UserNotifications/UserNotifications.h>
#import <objc/runtime.h>
#include <unistd.h>

// Coken surumun nedenini telefon bir sonraki acilista verir; Documents/cokme.txt dosyasina yazilir.
// Hicbir yere gonderilmez; oyuncu isterse Ayarlar'dan kopyalar.
@interface LimanCokme : NSObject <MXMetricManagerSubscriber>
@end

@implementation LimanCokme

- (void)didReceiveDiagnosticPayloads:(NSArray<MXDiagnosticPayload *> *)yukler API_AVAILABLE(ios(14.0)) {
	NSMutableString *m = [NSMutableString string];
	for (MXDiagnosticPayload *y in yukler) {
		for (MXCrashDiagnostic *c in y.crashDiagnostics) {
			NSString *yigin = [[NSString alloc] initWithData:c.callStackTree.JSONRepresentation encoding:NSUTF8StringEncoding];
			[m appendFormat:@"%@ surum %@ (%@) iOS %@\nneden %@\ntur %@ kod %@ sinyal %@\n%@\n\n", y.timeStampEnd, c.applicationVersion, c.metaData.applicationBuildVersion,
					c.metaData.osVersion, c.terminationReason, c.exceptionType, c.exceptionCode, c.signal, [yigin substringToIndex:MIN((NSUInteger)6000, yigin.length)]];
		}
	}
	if (m.length) {
		NSString *b = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
		[m writeToFile:[b stringByAppendingPathComponent:@"cokme.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
	}
}

@end

static LimanCokme *cokme;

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

/// Uygulama kapatilirken motor butun parcalari tek tek soker; o sirada calisan sahne, ses ve reklam parcalari
/// silinmis nesnelere dokunup coker. Oyun arka plana gecerken kaydedildigi icin burada sokmeden cikilir.
static void kapanis(id, SEL, UIApplication *) {
	if ([NSFileManager.defaultManager fileExistsAtPath:yol(@"bildirim_plan.json")]) {
		[LimanBildirim planla];
		[NSThread sleepForTimeInterval:0.2];
	}
	NSLog(@"LIMAN duzgun kapandi");
	_exit(0);
}

+ (void)load {
	BOOL kur = YES;
#if TARGET_OS_SIMULATOR
	// yalniz benzetici denemesi icin: LIMAN_ESKI motorun kendi kapanisini birakir, LIMAN_KAPAT sn sonra sistem kapatir
	kur = getenv("LIMAN_ESKI") == nullptr;
	if (const char *sn = getenv("LIMAN_KAPAT")) {
		// yavas benzeticide ana kuyruga sira gelmez: kapanis iki kare arasinda, cizim dongusunden cagrilir
		static double an = 0.0;
		static IMP asil = nullptr;
		an = CFAbsoluteTimeGetCurrent() + atof(sn);
		Method c = class_getInstanceMethod(objc_getClass("GDTView"), NSSelectorFromString(@"drawView"));
		asil = method_getImplementation(c);
		method_setImplementation(c, imp_implementationWithBlock(^(id v) {
			if (CFAbsoluteTimeGetCurrent() < an) {
				((void (*)(id, SEL))asil)(v, NSSelectorFromString(@"drawView"));
				return;
			}
			id h = [objc_getClass("GDTAppDelegateService") new];
			NSLog(@"LIMAN kapanis cagriliyor %d", [h respondsToSelector:@selector(applicationWillTerminate:)]);
			[h applicationWillTerminate:UIApplication.sharedApplication];
			NSLog(@"LIMAN motor kapanisi dondu");
			exit(0);
		}));
	}
#endif
	Method k = class_getInstanceMethod(objc_getClass("GDTAppDelegateService"), @selector(applicationWillTerminate:));
	if (kur && k) {
		method_setImplementation(k, (IMP)kapanis);
	}
	if (@available(iOS 14.0, *)) {
		cokme = [LimanCokme new];
		[MXMetricManager.sharedManager addSubscriber:cokme];
	}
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
