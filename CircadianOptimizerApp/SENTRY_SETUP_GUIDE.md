# Sentry Crash Reporting Setup Guide

**Date:** October 8, 2025
**Task:** P0 Task 2 - Add Crash Reporting
**Solution:** Sentry via Swift Package Manager

---

## Step 1: Create Sentry Account (5 min)

1. Go to https://sentry.io/signup/
2. Create free account
3. Create new project:
   - Platform: **iOS/Swift**
   - Project name: **CircadianOptimizer**
   - Alert frequency: **On every new issue**
4. Copy your **DSN** (looks like: `https://xxxxx@oxxxxx.ingest.sentry.io/xxxxx`)

---

## Step 2: Add Sentry SDK via Swift Package Manager (Manual in Xcode)

**In Xcode:**

1. Open `CircadianOptimizerApp.xcodeproj`
2. Go to **File → Add Packages...**
3. Enter package URL: `https://github.com/getsentry/sentry-cocoa`
4. Version: **8.36.0** or later
5. Click **Add Package**
6. Select **Sentry** and **SentryCrash** (both required)
7. Click **Add Package**

**OR via command line (I'll do this for you):**

This requires adding to the Xcode project file, which I'll prepare.

---

## Step 3: Initialize Sentry in App Entry Point

**File:** `CircadianOptimizerAppApp.swift`

See code below - I'll implement this for you.

---

## Step 4: Add Custom Context & Logging

Integrate with existing AppLogger to automatically send logs to Sentry.

---

## Step 5: Test Crash Reporting

1. Add test crash button (development only)
2. Build and run
3. Trigger test crash
4. Verify crash appears in Sentry dashboard

---

## Step 6: Configure Alerts

In Sentry dashboard:
1. Go to **Settings → Alerts**
2. Create alert rule:
   - **Trigger:** New issue created
   - **Action:** Email immediately
   - **Filter:** All issues
3. Add Slack integration (optional)

---

## Key Features to Enable

### 1. User Context
Tracks anonymous user IDs to see affected users
```swift
Sentry.configureScope { scope in
    scope.setUser(User(userId: anonymousUserId))
}
```

### 2. Breadcrumbs
Automatic tracking of:
- Navigation events
- UI interactions
- Network requests

### 3. Custom Tags
```swift
Sentry.configureScope { scope in
    scope.setTag(value: "3.0", key: "app_version")
    scope.setTag(value: stage.rawValue, key: "learning_stage")
}
```

### 4. Performance Monitoring (Optional)
Track app startup time, focus block creation time, etc.

---

## Privacy Considerations

**What Sentry Collects:**
- Crash stack traces
- Device model and OS version
- Custom context you add
- User interactions (breadcrumbs)

**What Sentry DOES NOT Collect:**
- Personal health data (unless you explicitly log it)
- User names or emails (unless you add them)
- Focus block content (unless you log it)

**Configuration for Privacy:**
- Set `beforeSend` to filter sensitive data
- Use anonymous user IDs only
- Avoid logging user-entered content
- Set `sendDefaultPii: false`

---

## Cost

**Free Tier:**
- 5,000 errors/month
- 10,000 performance transactions/month
- 30 days data retention
- Unlimited team members

**Should be sufficient for:**
- Development phase
- Beta testing (TestFlight)
- Early production (< 1,000 active users)

---

## Next Steps After Setup

1. **Test in Debug:** Trigger test crash, verify in Sentry
2. **Test in TestFlight:** Real device crash reporting
3. **Monitor for 1 week:** Check crash-free rate
4. **Set up alerts:** Email/Slack for critical errors
5. **Create dashboard:** Track key metrics (crash-free %, error frequency)

---

## Alternative: Firebase Crashlytics

If you prefer Firebase (more mobile-focused):
- **Pros:** Better mobile integration, Analytics included, ML Kit
- **Cons:** Requires Google account, less privacy-focused, bigger SDK
- **Setup:** Requires CocoaPods or manual framework setup

I recommend Sentry for now due to SPM ease and privacy focus. You can always switch later.
