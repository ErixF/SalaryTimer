//
//  AppStoreRegion.swift
//  SalaryTimer
//
//  Created by Eric Feng on 2026-12-31.
//

import StoreKit

/// Which App Store the customer uses. Every feature that needs the internet must check
/// `allowsOnlineFeatures` immediately before it goes online.
/// Nothing calls this yet: the app has no online features.
///
/// Only StoreKit's storefront decides the region. Don't fall back to `Locale`, language,
/// time zone, currency or IP address, and never store the result or use it to profile customers.
enum AppStoreRegion: Equatable {
    case chinaMainland
    case other(countryCode: String)
    /// StoreKit gave no storefront, or a code we don't recognise. Treated like China mainland.
    case unknown

    /// Pure mapping from StoreKit's ISO 3166-1 alpha-3 code ("CHN", "USA"), kept apart for tests.
    /// Hong Kong (HKG), Macau (MAC) and Taiwan (TWN) are separate storefronts and count as `.other`.
    init(countryCode: String?) {
        let code = countryCode?.uppercased() ?? ""
        guard code.count == 3, code.allSatisfy({ $0.isASCII && $0.isLetter }) else {
            self = .unknown
            return
        }
        self = code == "CHN" ? .chinaMainland : .other(countryCode: code)
    }

    /// Off in China mainland and whenever the region is unknown.
    var allowsOnlineFeatures: Bool {
        if case .other = self { return true }
        return false
    }

    /// Asks StoreKit each time. Don't store the result: the storefront can change.
    static func current() async -> AppStoreRegion {
        AppStoreRegion(countryCode: await Storefront.current?.countryCode)
    }
}
