// Magaza (StoreKit) ve odullu reklam (Google Mobile Ads). Oyun ile dosya uzerinden konusur, bkz. src/dukkan.gd:
//   dukkan_istek_N.json   oyun yazar, burada okunup silinir
//   dukkan_durum.json     burada yazilir
// Reklam kisisellestirilmez, izleme izni istenmez. Reklam kitapligi ancak oyun isteyince baslar.
#import <StoreKit/StoreKit.h>
#import <UIKit/UIKit.h>
#import <GoogleMobileAds/GoogleMobileAds.h>
#import <UserMessagingPlatform/UserMessagingPlatform.h>

#pragma clang diagnostic ignored "-Wdeprecated-declarations"

static NSString *const DENEME_UYGULAMA = @"ca-app-pub-3940256099942544~1458002511";

@interface LimanMagaza : NSObject <SKProductsRequestDelegate, SKPaymentTransactionObserver, GADFullScreenContentDelegate>
@end

@implementation LimanMagaza {
	NSMutableDictionary<NSString *, SKProduct *> *_urun;
	NSMutableDictionary *_durum;
	NSMutableDictionary<NSString *, SKPaymentTransaction *> *_bekleyen;
	NSArray *_kodlar;
	SKProductsRequest *_istek;
	dispatch_source_t _izleyici;
	NSTimer *_yokla;
	GADRewardedAd *_reklam;
	BOOL _reklamIstendi, _reklamBasladi, _yukleniyor, _odul, _basladi;
	int _reklamNo, _hataNo, _deneme;
	NSTimeInterval _magazaAn;
}

static NSString *belge(NSString *ad) {
	NSString *b = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
	return [b stringByAppendingPathComponent:ad];
}

+ (LimanMagaza *)tek {
	static LimanMagaza *m;
	static dispatch_once_t bir;
	dispatch_once(&bir, ^{
		m = [LimanMagaza new];
	});
	return m;
}

+ (void)load {
	[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *_) {
		[LimanMagaza.tek uyan];
	}];
}

- (instancetype)init {
	self = [super init];
	_urun = [NSMutableDictionary new];
	_bekleyen = [NSMutableDictionary new];
	_durum = [@{@"magaza" : @"yok", @"fiyat" : @{}, @"surec" : @"", @"hata" : @[], @"islemler" : @[], @"reklam" : @"yok", @"sonuc" : @[], @"gizlilik" : @NO} mutableCopy];
	return self;
}

- (void)yaz {
	NSData *v = [NSJSONSerialization dataWithJSONObject:_durum options:NSJSONWritingSortedKeys error:nil];
	[v writeToFile:belge(@"dukkan_durum.json") atomically:YES];
}

- (void)hata:(NSString *)neden {
	_durum[@"hata"] = @[ @(++_hataNo), neden ];
}

- (UIViewController *)ekran {
	UIWindow *p = nil;
	for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
		if ([s isKindOfClass:UIWindowScene.class]) {
			for (UIWindow *w in ((UIWindowScene *)s).windows) {
				if (w.isKeyWindow || !p) {
					p = w;
				}
			}
		}
	}
	UIViewController *v = p.rootViewController;
	while (v.presentedViewController) {
		v = v.presentedViewController;
	}
	return v;
}

- (void)uyan {
	if (!_izleyici) {
		int fd = open(belge(@"").fileSystemRepresentation, O_EVTONLY);
		if (fd >= 0) {
			_izleyici = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE, dispatch_get_main_queue());
			dispatch_source_set_event_handler(_izleyici, ^{
				[self istekBak];
			});
			dispatch_resume(_izleyici);
		}
	}
	if (!_yokla) {
		// klasor izleyicisi haber vermese de istekler bekletilmez
		_yokla = [NSTimer timerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *_) {
			[self istekBak];
		}];
		_yokla.tolerance = 0.3;
		[NSRunLoop.mainRunLoop addTimer:_yokla forMode:NSRunLoopCommonModes];
	}
	[self istekBak];
	// internet sonradan gelmis olabilir
	if (_basladi && _urun.count == 0) {
		[self urunleriSor];
	}
	if (_reklamBasladi && !_reklam) {
		[self reklamYukle];
	} else if (_reklamIstendi && !_reklamBasladi) {
		[self reklamHazirla];
	}
}

- (void)istekBak {
	NSFileManager *f = NSFileManager.defaultManager;
	NSMutableArray *l = [NSMutableArray new];
	for (NSString *ad in [f contentsOfDirectoryAtPath:belge(@"") error:nil]) {
		if ([ad hasPrefix:@"dukkan_istek_"] && [ad hasSuffix:@".json"]) {
			[l addObject:ad];
		}
	}
	[l sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
		return [a compare:b options:NSNumericSearch];
	}];
	for (NSString *ad in l) {
		NSData *v = [NSData dataWithContentsOfFile:belge(ad)];
		[f removeItemAtPath:belge(ad) error:nil];
		id q = v ? [NSJSONSerialization JSONObjectWithData:v options:0 error:nil] : nil;
		if ([q isKindOfClass:NSDictionary.class]) {
			[self isle:q];
		}
	}
}

- (void)isle:(NSDictionary *)q {
	NSString *ne = q[@"ne"];
	NSLog(@"LIMAN istek: %@", ne);
	if ([ne isEqualToString:@"basla"]) {
		_kodlar = q[@"kodlar"];
		if (!_basladi) {
			_basladi = YES;
			[SKPaymentQueue.defaultQueue addTransactionObserver:self];
		}
		[self urunleriSor];
		[self yaz];
	} else if ([ne isEqualToString:@"al"]) {
		SKProduct *u = _urun[q[@"kod"]];
		if (!u || !SKPaymentQueue.canMakePayments) {
			_durum[@"surec"] = @"";
			[self hata:u ? @"kapali" : @"magaza"];
		} else {
			_durum[@"surec"] = q[@"kod"];
			[SKPaymentQueue.defaultQueue addPayment:[SKPayment paymentWithProduct:u]];
		}
		[self yaz];
	} else if ([ne isEqualToString:@"geri_yukle"]) {
		_durum[@"surec"] = @"geri";
		[self yaz];
		[SKPaymentQueue.defaultQueue restoreCompletedTransactions];
	} else if ([ne isEqualToString:@"onay"]) {
		for (NSString *no in q[@"idler"]) {
			SKPaymentTransaction *t = _bekleyen[no];
			if (t) {
				[SKPaymentQueue.defaultQueue finishTransaction:t];
				[_bekleyen removeObjectForKey:no];
			}
		}
		[self islemYaz];
	} else if ([ne isEqualToString:@"reklam_hazirla"]) {
		_reklamIstendi = YES;
		[self reklamHazirla];
	} else if ([ne isEqualToString:@"reklam_goster"]) {
		[self reklamGoster:[q[@"no"] intValue]];
	} else if ([ne isEqualToString:@"gizlilik"]) {
		[UMPConsentForm presentPrivacyOptionsFormFromViewController:self.ekran completionHandler:^(NSError *h) {
			[self onayBak];
		}];
	}
}

#pragma mark - magaza

- (void)urunleriSor {
	NSTimeInterval an = NSDate.date.timeIntervalSince1970;
	if (_istek || _kodlar.count == 0 || an - _magazaAn < 10.0) {
		return;
	}
	_magazaAn = an;
	_istek = [[SKProductsRequest alloc] initWithProductIdentifiers:[NSSet setWithArray:_kodlar]];
	_istek.delegate = self;
	[_istek start];
}

- (void)productsRequest:(SKProductsRequest *)istek didReceiveResponse:(SKProductsResponse *)c {
	dispatch_async(dispatch_get_main_queue(), ^{
		NSMutableDictionary *f = [NSMutableDictionary new];
		for (SKProduct *u in c.products) {
			self->_urun[u.productIdentifier] = u;
			NSNumberFormatter *b = [NSNumberFormatter new];
			b.numberStyle = NSNumberFormatterCurrencyStyle;
			b.locale = u.priceLocale;
			f[u.productIdentifier] = [b stringFromNumber:u.price] ?: u.price.stringValue;
		}
		NSLog(@"LIMAN magaza: %lu urun, taninmayan %@", (unsigned long)c.products.count, c.invalidProductIdentifiers);
		self->_durum[@"fiyat"] = f;
		self->_durum[@"magaza"] = f.count ? @"hazir" : @"yok";
		self->_istek = nil;
		[self yaz];
	});
}

- (void)request:(SKRequest *)istek didFailWithError:(NSError *)h {
	dispatch_async(dispatch_get_main_queue(), ^{
		NSLog(@"LIMAN magaza hatasi: %@", h.localizedDescription);
		self->_istek = nil;
		self->_durum[@"magaza"] = @"yok";
		[self yaz];
	});
}

- (void)islemYaz {
	NSMutableArray *l = [NSMutableArray new];
	for (NSString *no in [_bekleyen.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
		[l addObject:@{@"id" : no, @"kod" : _bekleyen[no].payment.productIdentifier}];
	}
	_durum[@"islemler"] = l;
	[self yaz];
}

- (void)paymentQueue:(SKPaymentQueue *)k updatedTransactions:(NSArray<SKPaymentTransaction *> *)l {
	dispatch_async(dispatch_get_main_queue(), ^{
		for (SKPaymentTransaction *t in l) {
			BOOL benim = [self->_durum[@"surec"] isEqual:t.payment.productIdentifier];
			switch (t.transactionState) {
				case SKPaymentTransactionStatePurchased:
				case SKPaymentTransactionStateRestored:
					// oyun kaydina islenene kadar bitirilmez
					self->_bekleyen[t.transactionIdentifier ?: NSUUID.UUID.UUIDString] = t;
					break;
				case SKPaymentTransactionStateFailed:
					if (benim && t.error.code != SKErrorPaymentCancelled) {
						[self hata:@"odeme"];
					}
					[k finishTransaction:t];
					break;
				case SKPaymentTransactionStateDeferred:
					// aile onayi bekleniyor
					if (benim) {
						[self hata:@"bekliyor"];
					}
					break;
				default:
					continue;
			}
			if (benim) {
				self->_durum[@"surec"] = @"";
			}
		}
		[self islemYaz];
	});
}

- (void)paymentQueueRestoreCompletedTransactionsFinished:(SKPaymentQueue *)k {
	dispatch_async(dispatch_get_main_queue(), ^{
		self->_durum[@"surec"] = @"";
		[self hata:@"geri_tamam"];
		[self yaz];
	});
}

- (void)paymentQueue:(SKPaymentQueue *)k restoreCompletedTransactionsFailedWithError:(NSError *)h {
	dispatch_async(dispatch_get_main_queue(), ^{
		self->_durum[@"surec"] = @"";
		if (h.code != SKErrorPaymentCancelled) {
			[self hata:@"geri_hata"];
		}
		[self yaz];
	});
}

#pragma mark - reklam

- (void)reklamHazirla {
	if ([[NSBundle.mainBundle objectForInfoDictionaryKey:@"GADApplicationIdentifier"] isEqual:DENEME_UYGULAMA]) {
		// deneme kimliginin onay formu yoktur
		[self reklamBasla];
		return;
	}
	[UMPConsentInformation.sharedInstance requestConsentInfoUpdateWithParameters:[UMPRequestParameters new] completionHandler:^(NSError *h) {
		if (h) {
			[self onayBak];
			return;
		}
		[UMPConsentForm loadAndPresentIfRequiredFromViewController:self.ekran completionHandler:^(NSError *h2) {
			[self onayBak];
		}];
	}];
	// onceki acilista alinmis onay yeterlidir
	[self onayBak];
}

- (void)onayBak {
	dispatch_async(dispatch_get_main_queue(), ^{
		UMPConsentInformation *b = UMPConsentInformation.sharedInstance;
		self->_durum[@"gizlilik"] = @(b.privacyOptionsRequirementStatus == UMPPrivacyOptionsRequirementStatusRequired);
		[self yaz];
		if (b.canRequestAds) {
			[self reklamBasla];
		}
	});
}

- (void)reklamBasla {
	if (_reklamBasladi) {
		return;
	}
	_reklamBasladi = YES;
	GADRequestConfiguration *a = GADMobileAds.sharedInstance.requestConfiguration;
	a.maxAdContentRating = GADMaxAdContentRatingGeneral;
	[a setPublisherFirstPartyIDEnabled:NO];
	[GADMobileAds.sharedInstance startWithCompletionHandler:^(GADInitializationStatus *s) {
		NSLog(@"LIMAN reklam kitapligi hazir");
		dispatch_async(dispatch_get_main_queue(), ^{
			[self reklamYukle];
		});
	}];
}

- (void)reklamYukle {
	if (_yukleniyor || _reklam) {
		return;
	}
	_yukleniyor = YES;
	GADRequest *i = [GADRequest request];
	GADExtras *e = [GADExtras new];
	e.additionalParameters = @{@"npa" : @"1"};
	[i registerAdNetworkExtras:e];
	[GADRewardedAd loadWithAdUnitID:[NSBundle.mainBundle objectForInfoDictionaryKey:@"LimanOdulluReklam"] request:i completionHandler:^(GADRewardedAd *r, NSError *h) {
		dispatch_async(dispatch_get_main_queue(), ^{
			self->_yukleniyor = NO;
			NSLog(@"LIMAN reklam: %@", h ? h.localizedDescription : @"hazir");
			if (h) {
				// internet yok ya da reklam yok: giderek seyrelen yeniden deneme
				int64_t bekle = MIN(600, 30 << MIN(self->_deneme++, 5));
				dispatch_after(dispatch_time(DISPATCH_TIME_NOW, bekle * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
					[self reklamYukle];
				});
				return;
			}
			self->_deneme = 0;
			self->_reklam = r;
			r.fullScreenContentDelegate = self;
			self->_durum[@"reklam"] = @"hazir";
			[self yaz];
		});
	}];
}

- (void)reklamGoster:(int)no {
	_reklamNo = no;
	_odul = NO;
	UIViewController *v = self.ekran;
	NSError *h = nil;
	if (!_reklam || ![_reklam canPresentFromRootViewController:v error:&h]) {
		_reklam = nil;
		[self reklamSonu:@"hata"];
		return;
	}
	_durum[@"reklam"] = @"gosteriliyor";
	[self yaz];
	[_reklam presentFromRootViewController:v userDidEarnRewardHandler:^{
		self->_odul = YES;
	}];
}

- (void)reklamSonu:(NSString *)sonuc {
	_reklam = nil;
	_durum[@"reklam"] = @"yok";
	_durum[@"sonuc"] = @[ @(_reklamNo), sonuc ];
	[self yaz];
	[self reklamYukle];
}

- (void)adDidDismissFullScreenContent:(id<GADFullScreenPresentingAd>)r {
	[self reklamSonu:_odul ? @"odul" : @"vazgecti"];
}

- (void)ad:(id<GADFullScreenPresentingAd>)r didFailToPresentFullScreenContentWithError:(NSError *)h {
	[self reklamSonu:@"hata"];
}

@end
