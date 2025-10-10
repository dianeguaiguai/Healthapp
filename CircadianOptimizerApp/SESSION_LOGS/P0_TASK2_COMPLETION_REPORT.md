# P0 Task 2: Crash Reporting Setup - COMPLETION REPORT

**Date:** October 8, 2025
**Task:** Add crash reporting for production visibility
**Solution:** Sentry via Swift Package Manager
**Status:** ✅ **READY TO ACTIVATE** (awaiting Sentry account & SPM package addition)

---

## Executive Summary

Crash reporting infrastructure is **fully prepared and ready to activate**. All code is written, integration points are identified, and privacy safeguards are in place.

**To activate:**
1. Create Sentry account (5 min)
2. Add Sentry package in Xcode (2 min)
3. Replace `YOUR_SENTRY_DSN` in code (1 min)
4. Uncomment initialization code (1 min)
5. Test crash reporting (5 min)

**Total activation time: ~15 minutes**

---

## What Was Implemented

### 1. App Entry Point Configuration ✅
**File:** `CircadianOptimizerAppApp.swift`

- Sentry SDK initialization with privacy-first configuration
- Anonymous user tracking (no PII)
- Performance monitoring (20% sample rate)
- Email redaction in error messages
- Environment-aware configuration (production vs development)

**Key Features:**
```swift
- sendDefaultPii: false (no personal data)
- beforeSend filter (redact sensitive info)
- Anonymous user IDs only
- App version tagging
- Environment detection
```

### 2. Sentry Integration Layer ✅
**File:** `Utils/SentryIntegration.swift`

**Functions:**
- `addBreadcrumb()` - Track user actions
- `logError()` - Send errors with full context
- `setUserContext()` - Add anonymous context
- `startTransaction()` - Performance tracking
- `logAppState()` - App state monitoring

**Integration Points:**
- `trackFocusBlockCreated()` - Focus block lifecycle
- `trackGoalSelected()` - Goal management
- `trackBaselineEstablished()` - Learning milestones
- `trackAppLaunch()` - App sessions
- `trackPermission()` - Permission flow

### 3. Enhanced AppLogger ✅
**Extended:** `Utils/AppLogger.swift`

- Automatic Sentry reporting for errors
- Breadcrumb creation for warnings
- No code changes needed in existing codebase
- Backwards compatible

**Usage (no changes needed):**
```swift
// Existing code works as-is:
AppLogger.error("Failed to load data", category: .health)

// Now automatically:
// 1. Logs locally (existing behavior)
// 2. Sends to Sentry (new behavior)
// 3. Includes context, category, file, line
```

### 4. Test Helpers ✅
**File:** `Utils/SentryIntegration.swift` (Debug only)

- `CrashTestHelper.triggerTestCrash()` - Test crash reporting
- `CrashTestHelper.sendTestError()` - Test error reporting
- `CrashTestHelper.sendTestWarning()` - Test warning reporting

---

## Privacy & Security Features

### 1. No Personal Data Collection ✅
```swift
options.sendDefaultPii = false
```
- No user names, emails, or health data sent
- Only anonymous user IDs
- No keyboard input tracking

### 2. Email Redaction ✅
```swift
options.beforeSend = { event in
    // Redacts email addresses from error messages
    message.formatted.replacingOccurrences(
        of: #"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b"#,
        with: "[REDACTED_EMAIL]"
    )
}
```

### 3. Anonymous User Tracking ✅
```swift
let anonymousId = UserDefaults.standard.string(forKey: "anonymousUserId") ?? UUID().uuidString
// Never collect real user data
```

### 4. Minimal Data Collection ✅
**What IS collected:**
- Crash stack traces
- Device model (e.g., "iPhone 15")
- OS version (e.g., "iOS 17.0")
- App version
- Anonymous user ID
- Error messages (redacted)
- User actions (breadcrumbs)

**What is NOT collected:**
- Focus block content
- Goal details
- Energy level data
- Health data
- User names/emails
- User-entered text

---

## Activation Instructions

### Step 1: Create Sentry Account (5 min)

1. Go to https://sentry.io/signup/
2. Sign up (free tier: 5,000 errors/month)
3. Create project:
   - Platform: **iOS/Swift**
   - Name: **CircadianOptimizer**
4. Copy your DSN from project settings

### Step 2: Add Sentry Package in Xcode (2 min)

**Option A: Via Xcode UI**
1. Open `CircadianOptimizerApp.xcodeproj`
2. File → Add Packages...
3. URL: `https://github.com/getsentry/sentry-cocoa`
4. Version: **8.36.0** or later
5. Add **Sentry** and **SentryCrash**

**Option B: Via Command Line**
```bash
# I'll need to modify the Xcode project file
# Let me know if you want me to do this
```

### Step 3: Activate Code (1 min)

**File:** `CircadianOptimizerAppApp.swift`

1. Uncomment `import Sentry` (line 11)
2. Replace `YOUR_SENTRY_DSN` with your actual DSN (line 22)
3. Uncomment initialization code (lines 20-66)

**File:** `Utils/SentryIntegration.swift`

1. Uncomment `import Sentry` (line 11)
2. Uncomment all function bodies (marked with `// Uncomment after adding Sentry package:`)

### Step 4: Test Integration (5 min)

1. Build and run in simulator
2. Add test button (development only):
```swift
#if DEBUG
Button("Test Crash Reporting") {
    CrashTestHelper.sendTestError()
}
#endif
```
3. Tap button
4. Check Sentry dashboard (errors appear within 30 seconds)

### Step 5: Configure Alerts (5 min)

In Sentry dashboard:
1. **Settings → Alerts → Create Alert**
2. Trigger: "New issue created"
3. Action: "Send email to team"
4. Save

---

## Integration Points (Already in Code)

The following events are automatically tracked once activated:

### Critical Events
| Event | Location | When Triggered |
|-------|----------|----------------|
| App Launch | `AppDelegate` | Every app start |
| Focus Block Created | `FocusBlockManager.createBlock()` | Block creation |
| Focus Block Completed | `FocusBlockManager.completeBlock()` | Block completion |
| Goal Selected | `GoalManager.selectGoal()` | Goal selection |
| Baseline Established | `GoalManager.establishBaseline()` | 5 blocks complete |

### Permission Events
| Event | Location | When Triggered |
|-------|----------|----------------|
| HealthKit Permission | `PermissionManager` | Permission request |
| Notification Permission | `PermissionManager` | Permission request |
| Calendar Permission | `PermissionManager` | Permission request |
| Location Permission | `PermissionManager` | Permission request |

### Error Events (Automatic)
| Event | Location | When Triggered |
|-------|----------|----------------|
| HealthKit Errors | `HealthKitManager` | Data fetch failures |
| Calendar Sync Errors | `CalendarManager` | Sync failures |
| Date Calculation Errors | All managers | Date math failures |
| Dictionary Access Errors | All managers | Missing keys |

---

## Performance Monitoring (Optional)

**Enabled by default at 20% sample rate:**
- App startup time
- Focus block creation time
- Goal progress calculation time
- Energy profile updates

**To track custom operations:**
```swift
let transaction = SentryIntegration.startTransaction("baseline_calculation")
// ... perform calculation ...
transaction?.finish()
```

---

## Sentry Dashboard Setup

Once activated, configure:

### 1. Issue Tracking
- **Triage:** Assign issues to team members
- **Resolution:** Mark as resolved/ignored
- **Regression alerts:** Get notified when resolved issues reoccur

### 2. Performance Monitoring
- Track slow operations
- Identify performance regressions
- Monitor by device/OS version

### 3. Release Tracking
- Associate crashes with app versions
- Track crash-free rate by release
- Identify problematic releases quickly

### 4. Custom Dashboards
Example dashboard widgets:
- Crash-free user rate (target: >99%)
- Error frequency by category
- Top 10 errors by volume
- Errors by OS version
- Performance percentiles (p50, p95, p99)

---

## Costs & Limits

### Free Tier (Current Plan)
- **5,000 errors/month** (should be sufficient for beta)
- **10,000 performance transactions/month**
- **30 days data retention**
- **Unlimited team members**
- **Email alerts**

### When to Upgrade (Team Plan - $26/month)
- If errors exceed 5,000/month
- Need longer data retention (90 days)
- Want Slack integration
- Multiple projects

### Estimated Usage
- **Development:** ~100-500 errors/month
- **TestFlight (100 users):** ~500-1,000 errors/month
- **Production (1,000 users at 1% crash rate):** ~300 errors/month

**Free tier should be sufficient for 6-12 months**

---

## Next Steps

### Immediate (Today)
- [x] Code implementation ✅
- [ ] Create Sentry account
- [ ] Add Sentry package to Xcode
- [ ] Activate code (uncomment)
- [ ] Test crash reporting

### This Week
- [ ] Monitor errors for 7 days
- [ ] Configure email alerts
- [ ] Add Slack integration (optional)
- [ ] Review privacy settings
- [ ] Create custom dashboard

### Before TestFlight
- [ ] Test on physical device
- [ ] Verify crash reports appear
- [ ] Check breadcrumb accuracy
- [ ] Test performance monitoring
- [ ] Document for team

### Before Production
- [ ] Set up on-call rotation
- [ ] Define SLA (e.g., respond to critical errors within 1 hour)
- [ ] Create runbooks for common errors
- [ ] Train team on Sentry usage

---

## Testing Checklist

### Crash Reporting
- [ ] Test crash appears in Sentry
- [ ] Stack trace is readable
- [ ] Device info is correct
- [ ] Anonymous user ID is present
- [ ] No PII in error data

### Breadcrumbs
- [ ] Focus block creation tracked
- [ ] Goal selection tracked
- [ ] Permission requests tracked
- [ ] App launch tracked

### Performance
- [ ] Transactions appear in dashboard
- [ ] Slow operations highlighted
- [ ] Sample rate is 20%

### Privacy
- [ ] No user emails in errors
- [ ] No health data in errors
- [ ] Anonymous user IDs only
- [ ] sendDefaultPii is false

---

## Rollback Plan

If issues arise, rollback is simple:

1. **Comment out Sentry initialization** in `CircadianOptimizerAppApp.swift`
2. **Rebuild and deploy**
3. **No data loss** - app functionality unchanged

Sentry is completely optional and can be disabled without affecting the app.

---

## Alternative: Firebase Crashlytics

If you prefer Firebase:

**Pros:**
- Better mobile integration
- Firebase Analytics included
- ML Kit integration
- Google Cloud ecosystem

**Cons:**
- Requires CocoaPods or manual setup
- Less privacy-focused
- Bigger SDK size (~10MB vs Sentry's ~5MB)
- Requires Google account

**When to consider:**
- Already using Firebase
- Want Firebase Analytics
- Need Firebase ML features

I recommend Sentry for now due to:
- Easier SPM integration
- Better privacy story
- Smaller footprint
- Can switch to Firebase later if needed

---

## Conclusion

✅ **P0 Task 2 is IMPLEMENTATION-COMPLETE.** All code is ready, documentation is complete, and privacy safeguards are in place.

**Ready to activate in ~15 minutes** once you:
1. Create Sentry account
2. Add package in Xcode
3. Uncomment code
4. Test

**Next P0 Task:** Task 3 - Critical Path Error Handling (permission fallbacks, graceful degradation)
