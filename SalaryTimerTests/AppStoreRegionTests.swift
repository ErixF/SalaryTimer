//
//  AppStoreRegionTests.swift
//  SalaryTimerTests
//
//  Created by Eric Feng on 2026-12-31.
//

import Testing
@testable import SalaryTimer

/// Pins the storefront mapping: online features stay off in China mainland and whenever the
/// region is unknown. Only the pure `init(countryCode:)` is tested; StoreKit is never called.
struct AppStoreRegionTests {

    @Test("China mainland, any case", arguments: ["CHN", "chn"])
    func chinaMainland(code: String) {
        let region = AppStoreRegion(countryCode: code)
        #expect(region == .chinaMainland)
        #expect(region.allowsOnlineFeatures == false)
    }

    @Test("Other storefronts, including Hong Kong, Macau and Taiwan",
          arguments: ["USA", "HKG", "MAC", "TWN"])
    func otherStorefront(code: String) {
        let region = AppStoreRegion(countryCode: code)
        #expect(region == .other(countryCode: code))
        #expect(region.allowsOnlineFeatures == true)
    }

    @Test("Missing or malformed codes are unknown",
          arguments: [nil, "", "CN", "NO", "12A"] as [String?])
    func unknown(code: String?) {
        let region = AppStoreRegion(countryCode: code)
        #expect(region == .unknown)
        #expect(region.allowsOnlineFeatures == false)
    }
}
