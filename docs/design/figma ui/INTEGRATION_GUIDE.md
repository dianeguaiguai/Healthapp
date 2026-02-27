# Backend Integration Guide

## 🔄 Overview

This guide helps your backend team integrate with the Nurture Interface iOS app.

## 📡 API Endpoints

### 1. Get Current Health Data

**Endpoint:** `GET /api/health/current`

**Response:**
```json
{
  "metabolicScore": 75.5,
  "circadianScore": 45.0,
  "neuralScore": 88.2,
  "mood": "happy",
  "avatarMessage": "Great job staying hydrated!",
  "activities": {
    "water": [0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0],
    "meals": [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0],
    "coffee": [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    "exercise": [0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0],
    "sleep": [1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1],
    "light": [0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    "recovery": [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0]
  },
  "sleepData": {
    "isSleeping": false,
    "duration": 7.5
  },
  "timestamp": "2025-01-15T10:30:00Z"
}
```

**Notes:**
- Activities arrays have 24 elements (one per hour, 0-23)
- Scores range from 0-100
- Mood values: "happy", "neutral", "sad", "thirsty", "hungry"

---

### 2. Log Health Action

**Endpoint:** `POST /api/health/log-action`

**Request:**
```json
{
  "userId": "user-123",
  "actionType": "water",
  "timestamp": "2025-01-15T10:30:00Z"
}
```

**Action Types:**
- `water`
- `meals`
- `coffee`
- `exercise`
- `sleep`
- `light`
- `recovery`

**Response:**
```json
{
  "success": true,
  "updatedScores": {
    "metabolicScore": 80.5,
    "circadianScore": 47.0,
    "neuralScore": 91.2
  },
  "newMessage": "Nice! Keep hydrating throughout the day! 💧"
}
```

---

### 3. Get Optimal Windows

**Endpoint:** `GET /api/health/optimal-windows?userId=user-123`

**Response:**
```json
{
  "water": [
    {"startHour": 7, "endHour": 9, "color": "#10b981"},
    {"startHour": 12, "endHour": 14, "color": "#10b981"},
    {"startHour": 16, "endHour": 18, "color": "#10b981"}
  ],
  "meals": [
    {"startHour": 7, "endHour": 9, "color": "#fbbf24"},
    {"startHour": 12, "endHour": 14, "color": "#fbbf24"},
    {"startHour": 18, "endHour": 20, "color": "#fbbf24"}
  ],
  "coffee": [
    {"startHour": 9, "endHour": 11, "color": "#fb923c"},
    {"startHour": 13, "endHour": 15, "color": "#fb923c"}
  ],
  "exercise": [
    {"startHour": 6, "endHour": 8, "color": "#ef4444"},
    {"startHour": 16, "endHour": 19, "color": "#ef4444"}
  ],
  "sleep": [
    {"startHour": 22, "endHour": 24, "color": "#9333ea"},
    {"startHour": 0, "endHour": 7, "color": "#9333ea"}
  ],
  "light": [
    {"startHour": 6, "endHour": 9, "color": "#eab308"},
    {"startHour": 11, "endHour": 15, "color": "#eab308"}
  ],
  "recovery": [
    {"startHour": 7, "endHour": 9, "color": "#66ccab"},
    {"startHour": 19, "endHour": 21, "color": "#66ccab"}
  ]
}
```

**Notes:**
- Optimal windows should be personalized per user
- Consider chronotype (morning person vs night owl)
- Hours are in 24-hour format (0-23)

---

### 4. Get User Profile

**Endpoint:** `GET /api/user/profile?userId=user-123`

**Response:**
```json
{
  "userId": "user-123",
  "avatarConfig": {
    "type": "human",
    "skinTone": "#FFDAB9",
    "hairStyle": "short",
    "hairColor": "#654321"
  },
  "chronotype": "morning",
  "preferences": {
    "notificationsEnabled": true,
    "optimalTimeReminders": true
  }
}
```

---

### 5. Update Avatar Configuration

**Endpoint:** `PUT /api/user/avatar`

**Request:**
```json
{
  "userId": "user-123",
  "avatarConfig": {
    "type": "human",
    "skinTone": "#FFDAB9",
    "hairStyle": "long",
    "hairColor": "#000000"
  }
}
```

**Response:**
```json
{
  "success": true,
  "avatarConfig": { ... }
}
```

---

## 🧮 Score Calculation Logic

### Metabolic Pillar (0-100)

Factors:
- **Meal timing** (30%): Eating within optimal windows
- **Meal regularity** (25%): Consistent meal times
- **Hydration** (25%): Water intake frequency
- **Coffee timing** (20%): Caffeine not too late in day

Formula example:
```
metabolicScore = 
  (mealTimingScore * 0.3) +
  (mealRegularityScore * 0.25) +
  (hydrationScore * 0.25) +
  (caffeineTimingScore * 0.2)
```

### Circadian Pillar (0-100)

Factors:
- **Sleep timing** (40%): Sleep within optimal window
- **Sleep duration** (30%): 7-9 hours
- **Light exposure** (20%): Morning light critical
- **Consistency** (10%): Same wake/sleep times

Formula example:
```
circadianScore = 
  (sleepTimingScore * 0.4) +
  (sleepDurationScore * 0.3) +
  (lightExposureScore * 0.2) +
  (consistencyScore * 0.1)
```

### Neural Pillar (0-100)

Factors:
- **Cognitive capacity** (30%): Based on sleep + recovery
- **Focus periods** (25%): Avoiding distractions
- **Exercise** (25%): Physical activity boosts
- **Recovery** (20%): Meditation, rest periods

Formula example:
```
neuralScore = 
  (cognitiveCapacityScore * 0.3) +
  (focusScore * 0.25) +
  (exerciseScore * 0.25) +
  (recoveryScore * 0.2)
```

---

## 💬 Avatar Message Generation

### Message Logic

```python
def generate_avatar_message(energy_score, time_of_day, last_action):
    if energy_score >= 80:
        messages = [
            "I'm feeling amazing! You're taking great care of me! 🌟",
            "Wow! We're crushing it today! Keep it up! 💪",
            "I have so much energy! Let's conquer the world! 🚀"
        ]
    elif energy_score >= 60:
        messages = [
            "Doing pretty well! Let's keep up the good habits! 💪",
            "Feeling good! Maybe some water would help? 💧",
            "We're on the right track! 🎯"
        ]
    elif energy_score >= 40:
        messages = [
            "I could use a boost. How about some water or rest? 💧",
            "Feeling a bit low... Can we get some light or movement? ☀️",
            "Let's take better care of ourselves today 💙"
        ]
    else:
        messages = [
            "I'm not feeling my best... Can we prioritize some self-care? 😔",
            "I really need some attention... Sleep? Water? 💤",
            "Let's reset and focus on our health 🙏"
        ]
    
    # Personalize based on last action
    if last_action == "water":
        return "Thanks for the water! I'm feeling refreshed! 💧"
    elif last_action == "exercise":
        return "That workout felt great! I'm energized! 🏃"
    
    return random.choice(messages)
```

---

## 🎯 Optimal Window Personalization

### Chronotype Detection

**Morning Person (Lark):**
```json
{
  "wakeTime": "06:00",
  "sleepTime": "22:00",
  "peakEnergyHours": [8, 9, 10, 11]
}
```

**Night Owl:**
```json
{
  "wakeTime": "09:00",
  "sleepTime": "01:00",
  "peakEnergyHours": [14, 15, 16, 17, 18]
}
```

### Adaptive Windows

Adjust optimal windows based on:
1. **Historical data**: When user actually performs actions
2. **Success rate**: Higher scores when actions in certain windows
3. **User feedback**: Allow manual adjustments
4. **Sleep patterns**: Shift all windows based on wake time

---

## 📊 Real-time Updates

### WebSocket Support (Optional)

For real-time score updates across devices:

**Connect:**
```
ws://api.yourapp.com/ws?userId=user-123&token=...
```

**Server → Client Events:**
```json
{
  "event": "score_update",
  "data": {
    "metabolicScore": 82.0,
    "circadianScore": 48.5,
    "neuralScore": 93.0
  }
}
```

```json
{
  "event": "optimal_window_entered",
  "data": {
    "actionType": "coffee",
    "message": "Perfect time for coffee! ☕"
  }
}
```

---

## 🔒 Authentication

All endpoints require Bearer token:

```
Authorization: Bearer <jwt_token>
```

**Token Format:**
```json
{
  "userId": "user-123",
  "exp": 1705334400,
  "iat": 1705248000
}
```

---

## 🚨 Error Handling

### Standard Error Response

```json
{
  "error": {
    "code": "INVALID_ACTION_TYPE",
    "message": "Action type must be one of: water, meals, coffee, exercise, sleep, light, recovery",
    "timestamp": "2025-01-15T10:30:00Z"
  }
}
```

### HTTP Status Codes

- `200 OK` - Success
- `400 Bad Request` - Invalid input
- `401 Unauthorized` - Missing/invalid token
- `404 Not Found` - User not found
- `429 Too Many Requests` - Rate limit exceeded
- `500 Internal Server Error` - Server error

---

## 🔄 Data Sync Strategy

### Initial Load
1. App launches
2. Fetch `/api/health/current`
3. Display data immediately
4. Start real-time timer

### Action Logging
1. User taps FAB
2. **Optimistic update** (update UI immediately)
3. POST to `/api/health/log-action`
4. If success: Keep optimistic update
5. If fail: Rollback and show error

### Periodic Refresh
- Every 5 minutes: Sync with backend
- On app foreground: Fetch latest data
- On network reconnect: Full sync

---

## 📝 Sample Backend Code (Node.js/Express)

```javascript
// POST /api/health/log-action
app.post('/api/health/log-action', authenticateUser, async (req, res) => {
  const { userId, actionType, timestamp } = req.body;
  
  // Validate action type
  const validTypes = ['water', 'meals', 'coffee', 'exercise', 'sleep', 'light', 'recovery'];
  if (!validTypes.includes(actionType)) {
    return res.status(400).json({
      error: {
        code: 'INVALID_ACTION_TYPE',
        message: 'Invalid action type'
      }
    });
  }
  
  // Log action to database
  await db.healthActions.create({
    userId,
    actionType,
    timestamp: new Date(timestamp)
  });
  
  // Recalculate scores
  const updatedScores = await calculateScores(userId);
  
  // Generate new message
  const newMessage = generateAvatarMessage(
    updatedScores.energyScore,
    new Date().getHours(),
    actionType
  );
  
  res.json({
    success: true,
    updatedScores,
    newMessage
  });
});

// Helper function
async function calculateScores(userId) {
  const today = startOfDay(new Date());
  const actions = await db.healthActions.findAll({
    where: {
      userId,
      timestamp: { [Op.gte]: today }
    }
  });
  
  // Calculate metabolic score
  const metabolicScore = calculateMetabolicScore(actions);
  
  // Calculate circadian score
  const circadianScore = calculateCircadianScore(actions);
  
  // Calculate neural score
  const neuralScore = calculateNeuralScore(actions);
  
  return {
    metabolicScore,
    circadianScore,
    neuralScore,
    energyScore: (metabolicScore + circadianScore + neuralScore) / 3
  };
}
```

---

## 🧪 Testing

### Sample cURL Commands

```bash
# Get current health data
curl -X GET "http://api.yourapp.com/api/health/current" \
  -H "Authorization: Bearer <token>"

# Log water action
curl -X POST "http://api.yourapp.com/api/health/log-action" \
  -H "Authorization: Bearer <token>" \
  -H "Content-Type: application/json" \
  -d '{
    "userId": "user-123",
    "actionType": "water",
    "timestamp": "2025-01-15T10:30:00Z"
  }'

# Get optimal windows
curl -X GET "http://api.yourapp.com/api/health/optimal-windows?userId=user-123" \
  -H "Authorization: Bearer <token>"
```

---

## 📞 Support

For integration questions:
- **Slack**: #health-app-dev
- **Email**: dev-team@yourapp.com
- **Docs**: https://docs.yourapp.com/api

---

**Ready to integrate?** Start with the `/api/health/current` endpoint! 🚀
