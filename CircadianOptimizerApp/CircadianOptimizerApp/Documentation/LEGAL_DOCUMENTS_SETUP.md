# 📄 Legal Documents Setup Guide

## Overview

Your app now has comprehensive Privacy Policy and Terms of Service documents that meet App Store requirements. You need to host these online and ensure they're accessible via the URLs referenced in your app.

## Required URLs

Your app references these URLs in the settings:
- `https://circadianoptimizer.com/privacy` - Privacy Policy
- `https://circadianoptimizer.com/terms` - Terms of Service

## Quick Setup Options

### Option 1: GitHub Pages (Free, Recommended)

1. **Create a GitHub repository** named `circadianoptimizer.com`
2. **Upload your documents** as HTML files:
   ```
   /index.html
   /privacy/index.html
   /terms/index.html
   ```
3. **Enable GitHub Pages** in repository settings
4. **Configure custom domain** (if you own circadianoptimizer.com)

### Option 2: Simple Web Hosting

1. **Purchase domain**: `circadianoptimizer.com`
2. **Set up basic web hosting** (Netlify, Vercel, or traditional hosting)
3. **Convert Markdown to HTML** and upload
4. **Test URLs** to ensure they work

### Option 3: Temporary Solution

If you don't have a domain yet, you can:
1. Use GitHub Pages with default URL
2. Update your app URLs to point to GitHub Pages
3. Example: `https://yourusername.github.io/circadianoptimizer/privacy`

## HTML Conversion

Convert your Markdown files to HTML format:

### Privacy Policy HTML Template
```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Privacy Policy - Circadian Optimizer</title>
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            max-width: 800px;
            margin: 0 auto;
            padding: 20px;
            line-height: 1.6;
            color: #333;
        }
        h1, h2, h3 { color: #2c3e50; }
        .header { border-bottom: 2px solid #3498db; padding-bottom: 20px; margin-bottom: 30px; }
        .contact { background: #f8f9fa; padding: 20px; border-radius: 8px; margin-top: 30px; }
    </style>
</head>
<body>
    <div class="header">
        <h1>Privacy Policy - Circadian Optimizer</h1>
        <p><strong>Effective Date:</strong> November 8, 2025</p>
    </div>

    <!-- Insert your privacy policy content here -->

    <div class="contact">
        <h3>Contact Us</h3>
        <p>Email: privacy@circadianoptimizer.com</p>
    </div>
</body>
</html>
```

## App Store Connect Configuration

When submitting to App Store:

1. **Privacy Policy URL**: Enter your hosted privacy policy URL
2. **Support URL**: Enter your support page URL
3. **Marketing URL**: (Optional) Your main website

## Testing Your Setup

Before App Store submission:

```bash
# Test your URLs work
curl -I https://circadianoptimizer.com/privacy
curl -I https://circadianoptimizer.com/terms

# Check they return 200 OK status
```

## Important Notes

### Apple Requirements
- ✅ Privacy Policy must be accessible via direct URL
- ✅ Must be in English (at minimum)
- ✅ Must be accessible without account creation
- ✅ Must accurately reflect your app's data practices

### GDPR Compliance
- ✅ Clear explanation of data collection
- ✅ User rights and data control options
- ✅ Contact information for privacy requests
- ✅ Legal basis for processing

### Updates
- **Update documents** when app functionality changes
- **Notify users** of significant privacy changes
- **Version control** your legal documents

## Checklist Before App Submission

- [ ] Privacy Policy hosted at working URL
- [ ] Terms of Service hosted at working URL
- [ ] URLs tested from mobile devices
- [ ] Documents reflect actual app behavior
- [ ] Contact email addresses are active
- [ ] Legal review completed (recommended)

## Alternative: Local Display

If you can't host immediately, you could modify your app to display the policies locally:

```swift
// Add to your app
struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Embed your privacy policy text directly
                Text("Your privacy policy content here...")
                    .padding()
            }
        }
        .navigationTitle("Privacy Policy")
    }
}
```

However, **hosted URLs are strongly recommended** for App Store approval.

---

**Next Step**: Choose a hosting option and set up your legal document URLs before App Store submission.