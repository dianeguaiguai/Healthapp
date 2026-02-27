# Universal Links Setup Guide

## Overview

Universal Links allow your CircadianOptimizer app to handle `https://circadianoptimizer.app/invite/TOKEN` links, providing a seamless experience whether the app is installed or not.

## Required Files

### 1. Apple App Site Association (AASA) File

Create this file and place it at: `https://circadianoptimizer.app/.well-known/apple-app-site-association`

```json
{
    "applinks": {
        "details": [
            {
                "appIDs": [ "TEAMID.com.CircadianOptimizerApp" ],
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

**Important:** Replace `TEAMID` with your actual Apple Developer Team ID.

### 2. Web Fallback Page (HTML)

Create a web page at: `https://circadianoptimizer.app/invite/[TOKEN]`

```html
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Join CircadianOptimizer Family</title>
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            max-width: 600px;
            margin: 0 auto;
            padding: 40px 20px;
            text-align: center;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            color: white;
        }
        .card {
            background: white;
            border-radius: 20px;
            padding: 40px;
            color: #333;
            box-shadow: 0 20px 40px rgba(0,0,0,0.1);
        }
        .app-icon {
            width: 80px;
            height: 80px;
            border-radius: 20px;
            margin: 0 auto 20px;
            background: linear-gradient(135deg, #667eea, #764ba2);
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 40px;
        }
        .download-btn {
            display: inline-block;
            background: #007AFF;
            color: white;
            padding: 15px 30px;
            border-radius: 10px;
            text-decoration: none;
            margin: 20px 10px;
            font-weight: 600;
        }
        .download-btn:hover {
            background: #0056b3;
        }
        .fallback-link {
            margin-top: 30px;
            padding: 20px;
            background: #f8f9fa;
            border-radius: 10px;
            word-break: break-all;
        }
    </style>
</head>
<body>
    <div class="card">
        <div class="app-icon">🌙</div>

        <h1>You're Invited to Join CircadianOptimizer!</h1>

        <p>Someone has invited you to join their family on CircadianOptimizer - the app for tracking energy, sleep, and optimizing your daily rhythm.</p>

        <div class="download-section">
            <h2>Download the App</h2>

            <a href="https://apps.apple.com/app/circadianoptimizer/id[YOUR_APP_ID]" class="download-btn">
                📱 Download for iPhone
            </a>

            <p><small>After installing the app, return to this link to accept the invitation.</small></p>
        </div>

        <div class="fallback-link">
            <h3>Manual Setup</h3>
            <p>If the automatic invitation doesn't work, copy this invitation code and enter it manually in the app:</p>
            <code id="invite-token"></code>
        </div>
    </div>

    <script>
        // Extract invite token from URL
        const pathParts = window.location.pathname.split('/');
        const inviteToken = pathParts[pathParts.length - 1];
        document.getElementById('invite-token').textContent = inviteToken;

        // Try to open the app first
        const customSchemeUrl = `circadianoptimizer://invite/${inviteToken}`;

        // Attempt to open the app
        setTimeout(() => {
            window.location.href = customSchemeUrl;
        }, 500);
    </script>
</body>
</html>
```

## Server Configuration

### 1. MIME Type Configuration

Ensure your server serves the AASA file with the correct MIME type:

**Apache (.htaccess):**
```apache
<Files "apple-app-site-association">
    ForceType application/json
</Files>
```

**Nginx:**
```nginx
location /.well-known/apple-app-site-association {
    return 200 '{
        "applinks": {
            "details": [
                {
                    "appIDs": ["TEAMID.com.CircadianOptimizerApp"],
                    "components": [
                        {
                            "/": "/invite/*",
                            "comment": "Matches any family invite link"
                        }
                    ]
                }
            ]
        }
    }';
    add_header Content-Type application/json;
}
```

### 2. HTTPS Requirement

Universal Links **require HTTPS**. Ensure your domain has a valid SSL certificate.

## Testing Universal Links

### 1. Validate AASA File

Use Apple's validator: https://search.developer.apple.com/appsearch-validation-tool/

### 2. Test on Device

1. Send yourself a test link: `https://circadianoptimizer.app/invite/test123`
2. Tap the link in Messages, Mail, or Safari
3. Should open directly in your app (if installed)
4. Should show web page with App Store link (if not installed)

### 3. Debug Issues

- Check iOS device logs for Universal Links errors
- Ensure AASA file is accessible and valid JSON
- Verify Team ID matches your developer account
- Confirm app is installed with correct bundle ID

## Fallback Strategy

The app supports both Universal Links and custom scheme URLs:

1. **Universal Link** (preferred): `https://circadianoptimizer.app/invite/TOKEN`
2. **Custom Scheme** (fallback): `circadianoptimizer://invite/TOKEN`

If Universal Links fail, the system will automatically fall back to the custom scheme.

## Domain Setup Steps

1. **Purchase domain**: `circadianoptimizer.app`
2. **Set up hosting**: Any web hosting with HTTPS support
3. **Upload AASA file**: Place at `/.well-known/apple-app-site-association`
4. **Create invite pages**: Dynamic pages that handle `/invite/[TOKEN]` routes
5. **Test thoroughly**: Use Apple's validation tools

## Notes

- Universal Links are cached by iOS, so changes may take time to propagate
- Test on actual devices, not just simulators
- Consider using a web framework (Next.js, WordPress, etc.) for dynamic invite pages
- Monitor analytics to track invite conversions and fallback usage