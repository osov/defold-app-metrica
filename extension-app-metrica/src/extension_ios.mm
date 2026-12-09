#if defined(DM_PLATFORM_IOS)

#define DLIB_LOG_DOMAIN "AppMetrica"

#include "extension_private.h"
#include "extension_callback_private.h"

using namespace dmAppMetrica;

// AppMetrica SDK 7 (Swift Package Manager). The SDK 4 API (YMMYandexMetrica) is replaced
// by AMAAppMetrica.
#import <AppMetricaCore/AppMetricaCore.h>

namespace dmAppMetrica {
	void SendSimpleMessage(MessageId type, NSString *key, NSString *value) {
		char buffer[2048];
		uint32_t len = dmSnPrintf(buffer, sizeof(buffer), "{\"%s\": \"%s\"}", key.UTF8String, value.UTF8String);
		AddToQueueCallback(type, buffer);
	}

	AMAAdType stringToAdType(NSString *adType) {
		if ([adType isEqualToString:@"BANNER"]) {
			return AMAAdTypeBanner;
		} else if ([adType isEqualToString:@"REWARDED"]) {
			return AMAAdTypeRewarded;
		} else if ([adType isEqualToString:@"INTERSTITIAL"]) {
			return AMAAdTypeInterstitial;
		} else if ([adType isEqualToString:@"NATIVE"]) {
			return AMAAdTypeNative;
		} else if ([adType isEqualToString:@"APP_OPEN"]) {
			return AMAAdTypeAppOpen;
		}
		return AMAAdTypeUnknown;
	}
}

#define ExtensionInterface Extension_appmetrica_Interface

@interface ExtensionInterface : NSObject
@end

@implementation ExtensionInterface

-(id)init:(NSString*)apiKey {
	// nil for an invalid API key
	AMAAppMetricaConfiguration *configuration = [[AMAAppMetricaConfiguration alloc] initWithAPIKey:apiKey];
	if (configuration == nil) {
		dmLogError("AppMetrica: invalid API key '%s'", apiKey.UTF8String);
		return self;
	}
	//configuration.logsEnabled = YES;
	[AMAAppMetrica activateWithConfiguration:configuration];
	SendSimpleMessage(MSG_TYPE_NONE, @"init", apiKey);
	return self;
}

-(void)ReportEvent:(NSString*)event eventParameters:(NSString*)eventParameters {
	if (eventParameters.length == 0) {
		[AMAAppMetrica reportEvent:event onFailure:nil];
	} else {
		NSData *data = [eventParameters dataUsingEncoding:NSUTF8StringEncoding];
		NSError *err = nil;
		id params = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
		if (!err && [params isKindOfClass:[NSDictionary class]]) {
			[AMAAppMetrica reportEvent:event parameters:params onFailure:nil];
		}
	}
}

-(void)SendRevenue:(NSString*)money networkName:(NSString*)networkName adUnitId:(NSString*)adUnitId precision:(NSString*)precision adType:(NSString*)adType {
	NSDecimalNumber *revenue = [NSDecimalNumber decimalNumberWithString:money];
	if ([revenue isEqualToNumber:[NSDecimalNumber notANumber]]) {
		dmLogError("AppMetrica: invalid revenue '%s'", money.UTF8String);
		return;
	}
	AMAMutableAdRevenueInfo *adRevenue = [[AMAMutableAdRevenueInfo alloc] initWithAdRevenue:revenue currency:@"USD"];
	adRevenue.adNetwork = networkName;
	adRevenue.adUnitID = adUnitId;
	adRevenue.precision = precision;
	adRevenue.adType = stringToAdType(adType);
	[AMAAppMetrica reportAdRevenue:adRevenue onFailure:nil];
}

@end

/* #region C++ interface */

static ExtensionInterface *extension_instance;

namespace dmAppMetrica {
	void Initialize_Ext() {
		extension_instance = [ExtensionInterface alloc];
	}

	void ActivateApp() {
	}

	void Initialize(const char *api_key) {
		[extension_instance init:@(api_key)];
	}

	void ReportEvent(const char *event, const char *eventParameters) {
		[extension_instance ReportEvent:@(event) eventParameters:@(eventParameters)];
	}

	void SendRevenue(const char *money, const char *network_name, const char *ad_unit_id, const char *precision, const char *ad_type) {
		[extension_instance SendRevenue:@(money) networkName:@(network_name) adUnitId:@(ad_unit_id) precision:@(precision) adType:@(ad_type)];
	}
}

/* #endregion */

#endif
