# Universal Links Deployment Guide 🚀

## Overview

This guide provides step-by-step instructions to deploy Universal Links for CircadianOptimizer family invites. Follow these steps to activate `https://circadianoptimizer.app/invite/TOKEN` links.

## Prerequisites

- ✅ Phase 2 implementation completed (Universal Links code ready)
- 📱 Apple Developer Account
- 💳 Credit card for domain purchase (~$12/year)
- ⏰ 2-4 hours setup time

---

## Step 1: Domain Setup 🌐

### Purchase Domain

**Recommended Registrars:**
- **Namecheap** → namecheap.com (~$12/year)
- **Google Domains** → domains.google (~$12/year)
- **Cloudflare** → cloudflare.com (~$9/year)

**Domain to Purchase:** `circadianoptimizer.app`

### Alternative Domain Options
If `.app` is unavailable:
- `circadianoptimizer.health`
- `circadianoptimizer.io`
- `circadianoptimizer.me`

---

## Step 2: Web Hosting Setup 📦

### Option A: Vercel (Recommended - Free)

**1. Install Vercel CLI:**
```bash
npm install -g vercel
# or
yarn global add vercel
```

**2. Create Project:**
```bash
mkdir circadianoptimizer-web
cd circadianoptimizer-web
```

**3. Setup Project Structure:**
```
circadianoptimizer-web/
├── public/
│   ├── .well-known/
│   │   └── apple-app-site-association
│   ├── invite/
│   │   └── [token].html
│   └── index.html
├── vercel.json
└── package.json
```

### Option B: Netlify (Alternative - Free)

**1. Setup:**
```bash
# Create same folder structure as above
# Deploy by dragging folder to netlify.com
```

### Option C: Cloudflare Pages (Alternative - Free)

**1. Setup:**
```bash
# Connect GitHub repo to Cloudflare Pages
# Automatic deployments on push
```

---

## Step 3: Find Your Apple Team ID 🍎

**Required for AASA file configuration**

**Method 1: Developer Portal**
1. Visit [developer.apple.com](https://developer.apple.com)
2. Sign in → Account → Membership
3. Copy your **Team ID** (format: `ABC123DEF4`)

**Method 2: Xcode**
1. Open your CircadianOptimizer project in Xcode
2. Select project → Signing & Capabilities
3. Find **Team** dropdown → copy the ID in parentheses

**Method 3: App Store Connect**
1. Visit [appstoreconnect.apple.com](https://appstoreconnect.apple.com)
2. Users and Access → Keys → copy Team ID

---

## Step 4: Create Required Files 📁

### File 1: AASA Configuration

**Location:** `public/.well-known/apple-app-site-association`
**⚠️ No file extension!**

```json
{
    "applinks": {
        "details": [
            {
                "appIDs": [ "YOUR_TEAM_ID.com.CircadianOptimizerApp" ],
                "components": [
                    {
                        "/": "/invite/*",
                        "comment": "Matches any family invite link"
                    }
                ]
            }
        ]
    }
}
```

**🚨 CRITICAL: Replace `YOUR_TEAM_ID` with your actual Team ID!**

### File 2: Web Fallback Page

**Location:** `public/invite/index.html`

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>CircadianOptimizer Family Invite</title>
    <meta property="og:title" content="Join Our CircadianOptimizer Family!">
    <meta property="og:description" content="Track energy, optimize sleep, and stay motivated together.">

    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }

        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 20px;
        }

        .container {
            background: white;
            border-radius: 24px;
            padding: 48px;
            max-width: 480px;
            width: 100%;
            text-align: center;
            box-shadow: 0 32px 64px rgba(0,0,0,0.15);
        }

        .app-icon {
            width: 96px;
            height: 96px;
            border-radius: 22px;
            background: linear-gradient(135deg, #667eea, #764ba2);
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 48px;
            margin: 0 auto 32px;
            box-shadow: 0 8px 32px rgba(102, 126, 234, 0.3);
        }

        h1 {
            color: #1a1a1a;
            font-size: 28px;
            font-weight: 700;
            margin-bottom: 16px;
            line-height: 1.3;
        }

        .description {
            color: #666;
            font-size: 18px;
            line-height: 1.6;
            margin-bottom: 40px;
        }

        .download-btn {
            display: inline-flex;
            align-items: center;
            background: #000;
            color: white;
            text-decoration: none;
            padding: 16px 32px;
            border-radius: 12px;
            font-weight: 600;
            font-size: 16px;
            transition: transform 0.2s;
            margin: 8px;
        }

        .download-btn:hover {
            transform: translateY(-2px);
        }

        .manual-section {
            background: #f8f9fa;
            border-radius: 16px;
            padding: 32px;
            margin-top: 32px;
        }

        .invite-token {
            background: #e3f2fd;
            color: #1565c0;
            padding: 16px;
            border-radius: 8px;
            font-family: 'SF Mono', Monaco, monospace;
            font-size: 16px;
            font-weight: 600;
            letter-spacing: 1px;
            word-break: break-all;
            margin: 16px 0;
        }

        .copy-btn {
            background: #2196f3;
            color: white;
            border: none;
            padding: 12px 24px;
            border-radius: 8px;
            font-weight: 600;
            cursor: pointer;
        }

        @media (max-width: 480px) {
            .container { padding: 32px 24px; }
            h1 { font-size: 24px; }
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="app-icon">🌙</div>

        <h1>You're Invited to Join CircadianOptimizer!</h1>

        <p class="description">
            Someone has invited you to join their family on CircadianOptimizer.
            Track energy, optimize sleep patterns, and stay motivated together!
        </p>

        <!-- Update with your actual App Store link -->
        <a href="https://apps.apple.com/app/id[YOUR_APP_ID]"
           class="download-btn"
           target="_blank">
            📱 Download for iPhone
        </a>

        <div class="manual-section">
            <h3>📱 Manual Setup</h3>
            <p>Already have the app? Copy this invitation code:</p>
            <div class="invite-token" id="inviteToken">Loading...</div>
            <button class="copy-btn" onclick="copyToken()">Copy Code</button>
            <p style="margin-top: 16px; font-size: 14px; color: #666;">
                Open CircadianOptimizer → Family → Enter this code
            </p>
        </div>
    </div>

    <script>
        // Extract invite token from URL
        const pathSegments = window.location.pathname.split('/').filter(Boolean);
        const inviteToken = pathSegments[pathSegments.length - 1] || 'Invalid';

        document.getElementById('inviteToken').textContent = inviteToken;
        document.title = `Join CircadianOptimizer Family - ${inviteToken.slice(0, 8)}...`;

        // Copy functionality
        function copyToken() {
            navigator.clipboard.writeText(inviteToken).then(() => {
                const btn = document.querySelector('.copy-btn');
                const originalText = btn.textContent;
                btn.textContent = '✓ Copied!';
                btn.style.background = '#4caf50';

                setTimeout(() => {
                    btn.textContent = originalText;
                    btn.style.background = '#2196f3';
                }, 2000);
            });
        }

        // Auto-detect iOS and try to open app
        const isIOS = /iPad|iPhone|iPod/.test(navigator.userAgent);
        if (isIOS) {
            setTimeout(() => {
                window.location.href = `circadianoptimizer://invite/${inviteToken}`;
            }, 1000);
        }
    </script>
</body>
</html>
```

### File 3: Vercel Configuration

**Location:** `vercel.json`

```json
{
  "routes": [
    {
      "src": "/.well-known/apple-app-site-association",
      "dest": "/.well-known/apple-app-site-association",
      "headers": {
        "Content-Type": "application/json"
      }
    },
    {
      "src": "/invite/(.*)",
      "dest": "/invite/index.html"
    },
    {
      "src": "/",
      "dest": "/index.html"
    }
  ]
}
```

### File 4: Home Page (Optional)

**Location:** `public/index.html`

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>CircadianOptimizer - Optimize Your Daily Energy</title>
</head>
<body style="font-family: -apple-system, BlinkMacSystemFont, sans-serif; text-align: center; padding: 40px;">
    <h1>CircadianOptimizer</h1>
    <p>Optimize your daily energy and sleep patterns</p>
    <a href="https://apps.apple.com/app/id[YOUR_APP_ID]"
       style="display: inline-block; background: #007AFF; color: white; padding: 12px 24px; text-decoration: none; border-radius: 8px; margin-top: 20px;">
        Download on App Store
    </a>
</body>
</html>
```

---

## Step 5: Deploy to Hosting 🚀

### Vercel Deployment

**1. Login to Vercel:**
```bash
vercel login
```

**2. Deploy:**
```bash
# From your project directory
vercel --prod
```

**3. Configure Custom Domain:**
```bash
# Add domain in Vercel dashboard
# Follow DNS instructions provided
```

### DNS Configuration

**Add these DNS records at your domain registrar:**
```
Type: CNAME
Name: circadianoptimizer.app
Value: cname.vercel-dns.com

Type: CNAME
Name: www
Value: cname.vercel-dns.com
```

---

## Step 6: Testing & Validation 🧪

### 1. Validate AASA File

**Apple's Official Validator:**
```
https://search.developer.apple.com/appsearch-validation-tool/

Enter: https://circadianoptimizer.app
```

**Manual Check:**
```bash
# Should return JSON without errors
curl https://circadianoptimizer.app/.well-known/apple-app-site-association

# Check headers
curl -I https://circadianoptimizer.app/.well-known/apple-app-site-association
# Should show: Content-Type: application/json
```

### 2. Test URLs

**Web Fallback:**
```
https://circadianoptimizer.app/invite/test123
```

**Universal Link (on device):**
```
https://circadianoptimizer.app/invite/abc123def456
```

### 3. Device Testing

**Test Scenarios:**
1. **App Installed:** Link should open directly in app
2. **App Not Installed:** Should show web page with App Store link
3. **Custom Scheme Fallback:** `circadianoptimizer://invite/token` should still work

**Testing Method:**
1. Send invite link via Messages/Mail to your device
2. Tap the link (don't paste in Safari)
3. Verify correct behavior

---

## Step 7: Update App Store Links 🏪

**When your app is published, update these files:**

**In `invite/index.html`:**
```html
<!-- Replace [YOUR_APP_ID] with actual App Store ID -->
<a href="https://apps.apple.com/app/id1234567890">
```

**In `index.html`:**
```html
<!-- Same replacement -->
<a href="https://apps.apple.com/app/id1234567890">
```

---

## Troubleshooting 🔧

### Common Issues

**AASA File Not Loading:**
```bash
# Check file exists
curl https://circadianoptimizer.app/.well-known/apple-app-site-association

# Check MIME type
curl -I https://circadianoptimizer.app/.well-known/apple-app-site-association
# Should show: Content-Type: application/json
```

**Universal Links Not Working:**
```
✅ Verify Team ID is correct in AASA file
✅ Test on physical device (not simulator)
✅ App must be installed via App Store or TestFlight
✅ Bundle ID must match exactly: com.CircadianOptimizerApp
✅ Domain must use HTTPS (not HTTP)
✅ Clear Safari cache and try again
```

**Web Page Not Loading:**
```
✅ Check Vercel deployment status
✅ Verify DNS records are correct
✅ Wait for DNS propagation (up to 24 hours)
✅ Test with different browsers
```

### Debug Commands

**Test AASA:**
```bash
# Pretty print AASA content
curl -s https://circadianoptimizer.app/.well-known/apple-app-site-association | jq .

# Test specific invite page
curl -I https://circadianoptimizer.app/invite/test123
```

**Check DNS:**
```bash
# Verify DNS propagation
nslookup circadianoptimizer.app

# Check CNAME records
dig circadianoptimizer.app CNAME
```

---

## Checklist Summary ✅

**Pre-deployment:**
- [ ] Purchase domain: `circadianoptimizer.app`
- [ ] Find Apple Developer Team ID
- [ ] Set up Vercel account

**File Creation:**
- [ ] Create AASA file with correct Team ID
- [ ] Create invite fallback page
- [ ] Create Vercel configuration
- [ ] Create home page (optional)

**Deployment:**
- [ ] Deploy to Vercel
- [ ] Configure custom domain
- [ ] Set up DNS records
- [ ] Wait for DNS propagation

**Testing:**
- [ ] Validate AASA with Apple's tool
- [ ] Test web fallback pages
- [ ] Test Universal Links on device
- [ ] Test custom scheme fallback

**Post-launch:**
- [ ] Update App Store links when published
- [ ] Monitor Universal Links performance
- [ ] Set up analytics (optional)

---

## Estimated Timeline ⏰

- **Domain Purchase:** 10 minutes
- **File Creation:** 30 minutes
- **Deployment Setup:** 20 minutes
- **DNS Propagation:** 2-24 hours
- **Testing & Validation:** 30 minutes

**Total Active Work:** ~1.5 hours
**Total Time Including DNS:** 2-24 hours

---

## Cost Breakdown 💰

- **Domain:** $9-15/year
- **Hosting:** Free (Vercel/Netlify)
- **SSL Certificate:** Free (automatic)
- **Total:** $9-15/year

---

## Support Resources 📚

**Apple Documentation:**
- [Universal Links Guide](https://developer.apple.com/ios/universal-links/)
- [AASA File Specification](https://developer.apple.com/documentation/bundleresources/applinks)

**Hosting Documentation:**
- [Vercel Custom Domains](https://vercel.com/docs/concepts/projects/custom-domains)
- [Netlify Custom Domains](https://docs.netlify.com/domains-https/custom-domains/)

**Validation Tools:**
- [Apple AASA Validator](https://search.developer.apple.com/appsearch-validation-tool/)
- [Universal Links Tester](https://branch.io/resources/aasa-validator/)

---

**Ready to go live? Follow this guide step-by-step and your Universal Links will be working perfectly! 🚀**