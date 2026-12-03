#import <BUAdSDK/BUAdSDK.h>
#if __has_include(<OSETSDK/OSETSDK.h>)
#import <OSETSDK/OSETSDK.h>
#else
#import <Adset/OSETSDK.h>
#endif

NS_ASSUME_NONNULL_BEGIN

/// Converts public OSET native assets to the GroMore material contract.
@interface OSETCustomerGmNativeAdData : NSObject <BUMMediatedNativeAdData>
- (instancetype)initWithDataObject:(OSETNativeDataAdObject *)dataObject;
@end

NS_ASSUME_NONNULL_END
