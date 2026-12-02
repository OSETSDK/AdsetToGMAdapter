#import <objc/runtime.h>
#import "OSETCustomerGmBannerAdapter.h"
#import "OSETGmAdapterSupport.h"

// Banner 加载成功只返回视图，使用每轮代理绑定请求，避免旧视图污染新轮次。
@interface OSETGmBannerDelegateProxy : NSProxy
@property (nonatomic, weak) id target;
@property (nonatomic, copy) BOOL (^isCurrent)(void);
@end
@implementation OSETGmBannerDelegateProxy
- (BOOL)respondsToSelector:(SEL)selector { return self.isCurrent() && [self.target respondsToSelector:selector]; }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)selector {
    NSMethodSignature *signature = [self.target methodSignatureForSelector:selector];
    if (signature) return signature;
    struct objc_method_description method = protocol_getMethodDescription(@protocol(OSETBannerAdDelegate), selector, NO, YES);
    return method.types ? [NSMethodSignature signatureWithObjCTypes:method.types] : nil;
}
- (void)forwardInvocation:(NSInvocation *)invocation {
    id target = self.target;
    if (self.isCurrent() && [target respondsToSelector:invocation.selector]) [invocation invokeWithTarget:target];
}
@end

@interface OSETCustomerGmBannerAdapter () <OSETBannerAdDelegate>
@property (nonatomic, strong) OSETGmBannerDelegateProxy *requestDelegate;
@property (nonatomic, strong) OSETBannerAd *bannerAd;
@property (nonatomic, strong) OSETBaseView *bannerView;
@end

@implementation OSETCustomerGmBannerAdapter

- (void)loadBannerAdWithSlotID:(NSString *)slotID andSize:(CGSize)adSize parameter:(NSDictionary *)parameter {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self loadBannerAdWithSlotID:slotID andSize:adSize parameter:parameter]; });
        return;
    }

    self.bannerAd.delegate = nil;
    self.bannerAd = nil;
    self.bannerView = nil;
    UIViewController *controller = [self.bridge viewControllerForPresentingModalView];
    if (!slotID.length || !controller) {
        NSError *error = [NSError errorWithDomain:@"OSETGmBannerAdapter" code:72000
                                        userInfo:@{NSLocalizedDescriptionKey: @"Banner 广告位或展示控制器无效"}];
        [self.bridge bannerAd:self didLoadFailWithError:error ext:@{}];
        return;
    }

    CGFloat width = adSize.width > 0 ? adSize.width : CGRectGetWidth(controller.view.bounds);
    CGFloat height = adSize.height > 0 ? adSize.height : 80;
    self.bannerAd = [[OSETBannerAd alloc] initWithSlotId:slotID rootViewController:controller rect:CGRectMake(0, 0, width, height)];
    __weak typeof(self) weakSelf = self;
    __weak OSETBannerAd *request = self.bannerAd;
    OSETGmBannerDelegateProxy *proxy = [OSETGmBannerDelegateProxy alloc];
    proxy.target = self;
    proxy.isCurrent = ^BOOL { return request && weakSelf.bannerAd == request; };
    self.requestDelegate = proxy;
    self.bannerAd.delegate = (id<OSETBannerAdDelegate>)proxy;
    [self.bannerAd loadAdData];
}

- (BUMMediatedAdStatus)mediatedAdStatus {
    return self.bannerView ? BUMMediatedAdStatusNormal
        : BUMMediatedAdStatusMake(BUMMediatedAdStatusValueDeny, BUMMediatedAdStatusValueUnknown, BUMMediatedAdStatusValueDeny);
}

- (void)bannerDidReceiveSuccess:(id)banner slotId:(NSString *)slotId {
    if (![banner isKindOfClass:OSETBaseView.class]) {
        NSError *error = [NSError errorWithDomain:@"OSETGmBannerAdapter" code:72000
                                        userInfo:@{NSLocalizedDescriptionKey: @"奇点 Banner 未返回展示视图"}];
        [self bannerLoadToFailed:self.bannerAd error:error];
        return;
    }

    OSETBaseView *view = banner;
    self.bannerView = view;
    [self.bridge bannerAd:self didLoad:view ext:OSETGmLoadingExt(view.eCPM)];
}

- (void)bannerLoadToFailed:(id)banner error:(NSError *)error {
    if (!self.bannerAd || banner != self.bannerAd) { return; }
    self.bannerView = nil;
    [self.bridge bannerAd:self didLoadFailWithError:error ext:@{}];
}

- (void)bannerDidExposures:(id)banner {
    if (banner == self.bannerView) [self.bridge bannerAdDidBecomeVisible:self bannerView:banner];
}

- (void)bannerDidClick:(id)banner {
    if (banner == self.bannerView) [self.bridge bannerAdDidClick:self bannerView:banner];
}

- (void)bannerDidClose:(id)banner {
    if (banner != self.bannerView) { return; }
    self.bannerView = nil;
    self.bannerAd.delegate = nil;
    [self.bridge bannerAd:self bannerView:banner didClosedWithDislikeWithReason:nil];
}

- (void)didReceiveBidResult:(BUMMediaBidResult *)result {
    OSETGmReportBidResult(self.bannerView, result);
}

- (void)dealloc {
    _bannerAd.delegate = nil;
}

@end
